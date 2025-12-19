import 'dart:typed_data';
import 'dart:io';

import 'package:campus_chronicles/model/news_model.dart';
import 'package:campus_chronicles/repository/news_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class PostNewsController {
  final VoidCallback onUpdate;

  final TextEditingController titleController = TextEditingController();
  final TextEditingController subtitleController = TextEditingController();
  final TextEditingController contentController = TextEditingController();

  String? selectedCategoryId;

  XFile? pickedFile;
  Uint8List? webImageBytes;

  final NewsRepository newsRepository = NewsRepository();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  PostNewsController({required this.onUpdate});

  static const String communityCategoryName = 'Community';

  Future<void> pickImage() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return;

    if (kIsWeb) {
      webImageBytes = await file.readAsBytes();
      pickedFile = file;
    } else {
      pickedFile = file;
      webImageBytes = null;
    }

    onUpdate();
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    return newsRepository.fetchCategories();
  }

  Future<bool> _isPrivilegedUser(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final role = (doc.data()?['role'] ?? '').toString().toLowerCase();
      return role == 'admin' || role == 'moderator';
    } catch (_) {
      return false;
    }
  }

  Future<Map<String, dynamic>?> _getCommunityCategory() async {
    final cats = await newsRepository.fetchCategories();
    for (final c in cats) {
      final name = (c['name'] ?? '').toString().trim().toLowerCase();
      if (name == communityCategoryName.toLowerCase()) {
        final raw = c['id'];
        final int? id = (raw is int) ? raw : int.tryParse(raw.toString());
        if (id != null) {
          return {
            'id': id,
            'name': (c['name'] ?? communityCategoryName).toString()
          };
        }
      }
    }
    return null;
  }

  Future<bool> postNews(
    BuildContext context, {
    required bool forceCommunityIfNotPrivileged,
  }) async {
    final title = titleController.text.trim();
    final subtitle = subtitleController.text.trim();
    final content = contentController.text.trim();

    // No SnackBars here anymore — let UI layer show modal
    if (title.isEmpty || content.isEmpty) {
      return false;
    }

    final user = _auth.currentUser;
    if (user == null) {
      return false;
    }

    try {
      final isPrivileged = await _isPrivilegedUser(user.uid);

      // author info
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data() ?? {};

      final firstName = userData['first_name'] as String? ?? '';
      final lastName = userData['last_name'] as String? ?? '';
      String authorName = '$firstName $lastName'.trim();
      if (authorName.isEmpty) authorName = user.displayName ?? 'Unknown';

      final authorAvatar = userData['avatar_url'] as String? ?? user.photoURL;

      // upload image (optional)
      String? imgUrl;
      if (pickedFile != null || webImageBytes != null) {
        if (kIsWeb && webImageBytes != null) {
          imgUrl = await newsRepository.cloudinary.uploadImageBytes(
            webImageBytes!,
            'news_${DateTime.now().millisecondsSinceEpoch}',
          );
        } else if (!kIsWeb && pickedFile != null) {
          imgUrl = await newsRepository.cloudinary
              .uploadImage(File(pickedFile!.path));
        }
      }

      int categoryId;
      String categoryName;

      final mustForceCommunity = forceCommunityIfNotPrivileged && !isPrivileged;

      if (mustForceCommunity) {
        final community = await _getCommunityCategory();
        if (community == null) return false;

        categoryId = community['id'] as int;
        categoryName = community['name'].toString();
      } else {
        if (selectedCategoryId == null || selectedCategoryId!.isEmpty) {
          return false;
        }
        final int? parsed = int.tryParse(selectedCategoryId!);
        if (parsed == null) return false;

        categoryId = parsed;

        categoryName = '';
        final categories = await newsRepository.fetchCategories();
        for (final c in categories) {
          final raw = c['id'];
          final int? id = (raw is int) ? raw : int.tryParse(raw.toString());
          if (id == categoryId) {
            categoryName = (c['name'] ?? '').toString();
            break;
          }
        }
        if (categoryName.isEmpty) categoryName = 'Uncategorized';
      }

      final news = NewsModel(
        id: null,
        userId: user.uid,
        authorName: authorName,
        authorAvatar: authorAvatar,
        title: title,
        subtitle: subtitle,
        content: content,
        categoryId: categoryId,
        categoryName: categoryName,
        imgUrl: imgUrl,
        createdAt: DateTime.now(),
        status: isPrivileged ? 'approved' : 'pending',
        approvedBy: isPrivileged ? user.uid : null,
        approvedAt: isPrivileged ? DateTime.now() : null,
      );

      await newsRepository.addNews(news);

      // clear
      titleController.clear();
      subtitleController.clear();
      contentController.clear();
      pickedFile = null;
      webImageBytes = null;
      selectedCategoryId = null;
      onUpdate();

      return true;
    } on FirebaseException {
      return false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    titleController.dispose();
    subtitleController.dispose();
    contentController.dispose();
  }
}
