import 'dart:typed_data';
import 'dart:io';

import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/views/homepage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:campus_chronicles/repository/news_repository.dart';

class EditNewsView extends StatefulWidget {
  final Map<String, dynamic> newsData;
  final NewsRepository newsRepository;

  const EditNewsView({
    super.key,
    required this.newsData,
    required this.newsRepository,
  });

  @override
  State<EditNewsView> createState() => _EditNewsViewState();
}

class _EditNewsViewState extends State<EditNewsView> {
  late TextEditingController _titleController;
  late TextEditingController _subtitleController;
  late TextEditingController _contentController;

  File? _selectedImage; // For mobile
  Uint8List? _webImageBytes; // For web
  String? _uploadedImageUrl; // Existing image URL

  bool _isUpdating = false;

  String? _selectedCategory; // category_id as string
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();

    _titleController =
        TextEditingController(text: widget.newsData['title'] ?? '');
    _subtitleController =
        TextEditingController(text: widget.newsData['subtitle'] ?? '');
    _contentController =
        TextEditingController(text: widget.newsData['content'] ?? '');

    // Firestore field used in NewsList: 'img_url'
    _uploadedImageUrl = widget.newsData['img_url'] as String?;

    // category_id stored as int in Firestore
    _selectedCategory = widget.newsData['category_id']?.toString();

    _fetchCategories();
  }

  Future<void> _fetchCategories() async {
    try {
      final categories = await widget.newsRepository.fetchCategories();
      setState(() => _categories = categories);
    } catch (e) {
      await _showErrorModal('Failed to load categories: $e');
    }
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery);

    if (image != null) {
      if (kIsWeb) {
        final bytes = await image.readAsBytes();
        setState(() {
          _webImageBytes = bytes;
          _selectedImage = null;
        });
      } else {
        setState(() {
          _selectedImage = File(image.path);
          _webImageBytes = null;
        });
      }
    }
  }

  Future<void> _updateNews() async {
    if (_isUpdating) return;
    setState(() => _isUpdating = true);

    try {
      // In Firestore, 'id' is the document ID string
      final String? newsId = widget.newsData['id'] as String?;
      if (newsId == null || newsId.isEmpty) {
        throw Exception('Invalid news ID.');
      }

      String? newImageUrl = _uploadedImageUrl;

      // If user picked a new image, upload to Cloudinary using the existing CloudinaryRepository
      if (_selectedImage != null) {
        newImageUrl =
            await widget.newsRepository.cloudinary.uploadImage(_selectedImage!);
      } else if (_webImageBytes != null) {
        newImageUrl = await widget.newsRepository.cloudinary.uploadImageBytes(
          _webImageBytes!,
          'news_$newsId',
        );
      }

      // Update news document in Firestore using the repository
      await widget.newsRepository.updateNewsById(
        newsId,
        title: _titleController.text.trim(),
        subtitle: _subtitleController.text.trim(),
        content: _contentController.text.trim(),
        newImageFilePath: newImageUrl,
        categoryId: (_selectedCategory != null && _selectedCategory!.isNotEmpty)
            ? int.tryParse(_selectedCategory!)
            : null,
      );

      if (mounted) {
        await CrudModals.success(
          context,
          title: 'Updated!',
          message: 'News updated successfully!',
          buttonText: 'Done',
        );

        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const Homepage()),
          (route) => false,
        );
      }
    } catch (e) {
      await _showErrorModal('Failed to update news: $e');
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _showErrorModal(String message) async {
    if (!mounted) return;
    await CrudModals.error(
      context,
      title: 'Something went wrong',
      message: message,
      buttonText: 'Okay',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _subtitleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ImageProvider imageProvider;
    if (_webImageBytes != null) {
      imageProvider = MemoryImage(_webImageBytes!);
    } else if (_selectedImage != null) {
      imageProvider = FileImage(_selectedImage!);
    } else if (_uploadedImageUrl != null && _uploadedImageUrl!.isNotEmpty) {
      imageProvider = NetworkImage(_uploadedImageUrl!);
    } else {
      imageProvider =
          const AssetImage('assets/placeholder.png'); // fallback asset
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit News'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Image picker
            GestureDetector(
              onTap: _pickImage,
              child: Container(
                height: 150,
                width: double.infinity,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(10),
                  image: DecorationImage(
                    image: imageProvider,
                    fit: BoxFit.cover,
                  ),
                ),
                child: (_webImageBytes == null &&
                        _selectedImage == null &&
                        (_uploadedImageUrl == null ||
                            _uploadedImageUrl!.isEmpty))
                    ? const Center(child: Text('Tap to select image'))
                    : null,
              ),
            ),
            const SizedBox(height: 10),

            // Title
            TextField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),

            // Subtitle
            TextField(
              controller: _subtitleController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Subtitle',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),

            // Category
            DropdownButtonFormField<String>(
              value: _selectedCategory,
              onChanged: (value) => setState(() => _selectedCategory = value),
              items: _categories
                  .map(
                    (category) => DropdownMenuItem(
                      value: category['id'].toString(),
                      child: Text(category['name']),
                    ),
                  )
                  .toList(),
              decoration: const InputDecoration(
                labelText: 'Category',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),

            // Content
            TextField(
              controller: _contentController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Content',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),

            // Save button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: _isUpdating ? null : _updateNews,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[800],
                  foregroundColor: Colors.white,
                ),
                child: _isUpdating
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
