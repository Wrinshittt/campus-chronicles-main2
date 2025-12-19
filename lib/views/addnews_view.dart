import 'dart:io';

import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/controller/addNewsController.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class PostNewsPage extends StatefulWidget {
  final bool isPrivileged; // admin or moderator

  const PostNewsPage({super.key, this.isPrivileged = false});

  @override
  State<PostNewsPage> createState() => _PostNewsPageState();
}

class _PostNewsPageState extends State<PostNewsPage> {
  late final PostNewsController controller;
  bool isLoading = false;

  List<Map<String, dynamic>> categories = [];
  String? selectedCategoryId;

  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _cardBorder = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);

  @override
  void initState() {
    super.initState();
    controller = PostNewsController(onUpdate: () => setState(() {}));
    _fetchCategories();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _fetchCategories() async {
    setState(() => isLoading = true);

    final fetched = await controller.fetchCategories();
    if (!mounted) return;

    if (fetched.isEmpty) {
      setState(() => isLoading = false);

      // ✅ MODAL instead of SnackBar
      await CrudModals.error(
        context,
        title: 'Failed to load',
        message: 'We couldn’t load categories. Please try again.',
      );
      return;
    }

    fetched.sort((a, b) =>
        (a['name'] ?? '').toString().compareTo((b['name'] ?? '').toString()));

    setState(() {
      categories = fetched;

      // ✅ only admin/mod can pick a category, so preselect first only for privileged
      selectedCategoryId =
          widget.isPrivileged ? categories.first['id'].toString() : null;

      controller.selectedCategoryId = selectedCategoryId;
      isLoading = false;
    });
  }

  Future<void> _handlePostNews() async {
    setState(() => isLoading = true);

    controller.selectedCategoryId = selectedCategoryId;

    final success = await controller.postNews(
      context,
      forceCommunityIfNotPrivileged: !widget.isPrivileged,
    );

    if (!mounted) return;
    setState(() => isLoading = false);

    if (success) {
      // ✅ MODAL success (clear + engaging)
      await CrudModals.success(
        context,
        title: 'Posted!',
        message: widget.isPrivileged
            ? 'Your news post is now live.'
            : 'Your community post has been submitted for approval',
        buttonText: 'Done',
      );

      if (!mounted) return;
      Navigator.pop(context, true);
    } else {
      // ✅ MODAL error (instead of silent failure / snackbars)
      await CrudModals.error(
        context,
        title: 'Posting failed',
        message:
            'We couldn’t publish your post. Please check your inputs and try again.',
        buttonText: 'Okay',
      );
    }
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
    Widget? prefixIcon,
    bool alignLabelWithHint = false,
    EdgeInsetsGeometry? contentPadding,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      alignLabelWithHint: alignLabelWithHint,
      filled: true,
      fillColor: const Color(0xFFF9FAFB),
      labelStyle: const TextStyle(fontWeight: FontWeight.w700),
      hintStyle:
          const TextStyle(color: _textMuted, fontWeight: FontWeight.w600),
      contentPadding: contentPadding ??
          const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _cardBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.red[800]!, width: 1.4),
      ),
    );
  }

  Widget _buildImagePickerCard() {
    final hasImage =
        controller.pickedFile != null || controller.webImageBytes != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
        boxShadow: const [
          BoxShadow(
            blurRadius: 18,
            offset: Offset(0, 8),
            color: Color(0x12000000),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Material(
          color: Colors.white,
          child: InkWell(
            onTap: isLoading ? null : controller.pickImage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 240,
                  width: double.infinity,
                  child: hasImage
                      ? Stack(
                          fit: StackFit.expand,
                          children: [
                            if (kIsWeb)
                              Image.memory(controller.webImageBytes!,
                                  fit: BoxFit.cover)
                            else
                              Image.file(File(controller.pickedFile!.path),
                                  fit: BoxFit.cover),
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    Color(0x66000000),
                                    Color(0x00000000),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.add_photo_alternate_rounded,
                                  size: 36, color: Colors.red[800]),
                              const SizedBox(height: 10),
                              const Text(
                                'Tap to upload cover image',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'JPG/PNG recommended',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: _textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _cardBorder),
        boxShadow: const [
          BoxShadow(
            blurRadius: 18,
            offset: Offset(0, 8),
            color: Color(0x12000000),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Post Details',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: _textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.titleController,
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(
                label: 'Title',
                hint: 'Enter a clear headline',
                prefixIcon: const Icon(Icons.title_rounded),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller.subtitleController,
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(
                label: 'Subtitle',
                hint: 'Optional short summary',
                prefixIcon: const Icon(Icons.short_text_rounded),
              ),
            ),
            const SizedBox(height: 12),

            // ✅ only admin/mod can select category
            if (widget.isPrivileged) ...[
              DropdownButtonFormField<String>(
                value: selectedCategoryId,
                decoration: _fieldDecoration(
                  label: 'Category',
                  hint: 'Choose a category',
                  prefixIcon: const Icon(Icons.local_offer_outlined),
                ),
                items: categories.map((category) {
                  return DropdownMenuItem(
                    value: category['id'].toString(),
                    child: Text(
                      (category['name'] ?? '').toString(),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    selectedCategoryId = value;
                    controller.selectedCategoryId = value;
                  });
                },
              ),
              const SizedBox(height: 12),
            ],

            TextField(
              minLines: 8,
              maxLines: null,
              maxLength: 1000,
              controller: controller.contentController,
              decoration: _fieldDecoration(
                label: 'Description',
                hint: 'Write the full story here...',
                alignLabelWithHint: true,
                contentPadding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
                prefixIcon: const Icon(Icons.description_outlined),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _cardBorder)),
        ),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: FilledButton.icon(
            onPressed: isLoading ? null : _handlePostNews,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red[800],
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.publish_rounded),
            label: Text(
              isLoading ? 'Posting...' : 'Post',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: AppBar(
        title: Text(widget.isPrivileged ? 'Post News' : 'Post to Community'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 100),
        child: Column(
          children: [
            _buildImagePickerCard(),
            const SizedBox(height: 12),
            _buildFormCard(),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(),
    );
  }
}
