import 'dart:io';
import 'dart:typed_data';

import 'package:campus_chronicles/auth/auth_service.dart';
import 'package:campus_chronicles/repository/cloudinary_repository.dart';
import 'package:campus_chronicles/views/homepage.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();

  String _profileImageUrl = "";
  bool _isUpdating = false;

  final _authService = AuthService();
  final _firestore = FirebaseFirestore.instance;
  final _auth = fb.FirebaseAuth.instance;

  late final CloudinaryRepository _cloudinary;

  // --- Limits / validation ---
  static const int _maxBytes = 10 * 1024 * 1024; // 10MB
  static const List<String> _allowedExts = [
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
  ];

  @override
  void initState() {
    super.initState();

    _cloudinary = CloudinaryRepository(
      cloudName: 'campus-chronicles',
      uploadPreset: 'campus-chronicles',
    );

    _fetchUserData();
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFFB71C1C),
        content: Text(msg, style: const TextStyle(color: Colors.white)),
      ),
    );
  }

  void _showSuccess(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _fetchUserData() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final doc = await _firestore.collection('users').doc(user.uid).get();
    final data = doc.data() ?? {};

    final firstName = data['first_name'] as String? ?? '';
    final lastName = data['last_name'] as String? ?? '';
    final avatarUrl = data['avatar_url'] as String? ?? '';
    final email = user.email ?? '';

    if (!mounted) return;
    setState(() {
      _firstNameController.text = firstName;
      _lastNameController.text = lastName;
      _emailController.text = email;
      _profileImageUrl =
          avatarUrl.isNotEmpty ? avatarUrl : 'https://via.placeholder.com/150';
    });
  }

  Future<void> _uploadProfilePicture() async {
    final picker = ImagePicker();

    final pickedFile = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85, // optional compression
    );

    if (pickedFile == null) return;

    final user = _auth.currentUser;
    if (user == null) return;

    // ---------- EXTENSION CHECK ----------
    final fileName = pickedFile.name.toLowerCase();
    final ext = fileName.contains('.') ? fileName.split('.').last : '';

    if (!_allowedExts.contains(ext)) {
      _showError('Only image files are allowed (JPG, PNG, WEBP, GIF).');
      return;
    }

    // ---------- MIME CHECK (blocks renamed mp4 -> jpg) ----------
    if (pickedFile.mimeType != null &&
        !pickedFile.mimeType!.toLowerCase().startsWith('image/')) {
      _showError('Invalid file type. Please select an image.');
      return;
    }

    // ---------- SIZE CHECK (10MB) ----------
    try {
      final bytesLen = await pickedFile.length();
      if (bytesLen > _maxBytes) {
        final mb = (bytesLen / (1024 * 1024)).toStringAsFixed(2);
        _showError('File is too large ($mb MB). Max allowed is 10 MB.');
        return;
      }
    } catch (_) {
      // If length() fails on some platform/version, we still validate using bytes below (web path).
      // For mobile, length() should work; for web we can also validate after readAsBytes.
    }

    try {
      String imageUrl;

      if (kIsWeb) {
        // Web: validate size again using bytes, then upload
        final Uint8List bytes = await pickedFile.readAsBytes();
        if (bytes.lengthInBytes > _maxBytes) {
          final mb = (bytes.lengthInBytes / (1024 * 1024)).toStringAsFixed(2);
          _showError('File is too large ($mb MB). Max allowed is 10 MB.');
          return;
        }
        imageUrl = await _cloudinary.uploadImageBytes(bytes, pickedFile.name);
      } else {
        // Mobile: upload File
        final file = File(pickedFile.path);

        // Extra safety size check on file
        final size = await file.length();
        if (size > _maxBytes) {
          final mb = (size / (1024 * 1024)).toStringAsFixed(2);
          _showError('File is too large ($mb MB). Max allowed is 10 MB.');
          return;
        }

        imageUrl = await _cloudinary.uploadImage(file);
      }

      if (!mounted) return;

      setState(() {
        _profileImageUrl = imageUrl;
      });

      await _firestore.collection('users').doc(user.uid).update({
        'avatar_url': imageUrl,
        'updated_at': FieldValue.serverTimestamp(),
      });

      _showSuccess('Profile picture updated successfully!');
    } catch (e) {
      _showError('Error uploading image: $e');
    }
  }

  Future<void> _updateUserData() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isUpdating = true);

    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final fullName =
          '${_firstNameController.text.trim()} ${_lastNameController.text.trim()}';

      await _authService.updateUserName(fullName);

      await _firestore.collection('users').doc(user.uid).update({
        'avatar_url': _profileImageUrl,
        'updated_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const Homepage()),
      );

      _showSuccess('Profile updated successfully!');
    } catch (e) {
      _showError('Error updating profile: $e');
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Profile"),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          const SizedBox(height: 20),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0),
            child: Column(
              children: [
                Text(
                  "Manage Your Profile",
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 8),
                Text(
                  "Update your name and profile picture to personalize your experience. "
                  "Keeping your profile information up to date ensures better communication "
                  "and a more tailored experience within the app. Your email is linked to your "
                  "account for security purposes and cannot be changed.",
                  style: TextStyle(fontSize: 15, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      GestureDetector(
                        onTap: _uploadProfilePicture,
                        child: CircleAvatar(
                          radius: 100,
                          backgroundImage: _profileImageUrl.isNotEmpty
                              ? NetworkImage(_profileImageUrl)
                              : null,
                          backgroundColor: Colors.grey[300],
                          child: _profileImageUrl.isEmpty
                              ? const Icon(Icons.person, size: 80)
                              : const Align(
                                  alignment: Alignment.bottomRight,
                                  child: CircleAvatar(
                                    radius: 15,
                                    backgroundColor: Colors.white,
                                    child: Icon(
                                      Icons.camera_alt,
                                      size: 18,
                                      color: Colors.black,
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "First Name",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextFormField(
                        controller: _firstNameController,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? "First name is required"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "Last Name",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextFormField(
                        controller: _lastNameController,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => value == null || value.isEmpty
                            ? "Last name is required"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "Email",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      TextFormField(
                        controller: _emailController,
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                        ),
                        readOnly: true,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: _isUpdating ? null : _updateUserData,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red[800],
                          ),
                          child: _isUpdating
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : const Text(
                                  "Update Profile",
                                  style: TextStyle(color: Colors.white),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
