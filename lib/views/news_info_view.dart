import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/repository/news_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'edit_news.dart';

class NewsInfoView extends StatefulWidget {
  final Map<String, dynamic> newsData;
  final NewsRepository newsRepository;

  const NewsInfoView({
    super.key,
    required this.newsData,
    required this.newsRepository,
  });

  @override
  State<NewsInfoView> createState() => _NewsInfoViewState();
}

class _NewsInfoViewState extends State<NewsInfoView> {
  final _commentController = TextEditingController();
  final _firestore = FirebaseFirestore.instance;
  final _auth = fb.FirebaseAuth.instance;

  String? currentUserId;
  bool _isBusy = false;

  // ---------------- THEME (RED) ----------------
  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _cardBorder = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textBody = Color(0xFF374151);
  static const Color _danger = Color(0xFFB42318);

  static const Color _accent = Color(0xFFB71C1C); // deep red
  static const Color _accentSoft = Color(0xFFFFE4E6); // soft red background

  @override
  void initState() {
    super.initState();
    currentUserId = _auth.currentUser?.uid;
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String get _newsId => (widget.newsData['id'] ?? '').toString();

  bool get _isCommunity {
    final name = (widget.newsData['category_name'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return name == 'community';
  }

  // ---------------- LOADING (BLOCKING) ----------------
  void _showLoader(String text) {
    if (!mounted) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => WillPopScope(
        onWillPop: () async => false,
        child: Dialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
            child: Row(
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _hideLoader() async {
    if (!mounted) return;
    await Navigator.of(context, rootNavigator: true).maybePop();
  }

  // ---------------- STREAMS ----------------
  Stream<QuerySnapshot<Map<String, dynamic>>> _commentsStream() {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .orderBy('created_at_client', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _repliesStream(String commentId) {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('replies')
        .orderBy('created_at_client', descending: false)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _commentLikesStream(
      String commentId) {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('likes')
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _commentUserLikeDoc(
      String commentId, String uid) {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('likes')
        .doc(uid)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _replyLikesStream(
      String commentId, String replyId) {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('replies')
        .doc(replyId)
        .collection('likes')
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> _replyUserLikeDoc(
    String commentId,
    String replyId,
    String uid,
  ) {
    return _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('replies')
        .doc(replyId)
        .collection('likes')
        .doc(uid)
        .snapshots();
  }

  // ---------------- HELPERS ----------------
  DateTime _safeDate(dynamic raw) {
    if (raw == null) return DateTime.now();
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) {
      final dt = DateTime.tryParse(raw);
      if (dt != null) return dt;
    }
    return DateTime.now();
  }

  String _smartTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.isNegative) return DateFormat('MMM d, yyyy • h:mm a').format(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  String formatDate(dynamic timestamp) {
    try {
      return _smartTime(_safeDate(timestamp));
    } catch (_) {
      return "Unknown date";
    }
  }

  Future<Map<String, String>> _currentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null) return {'name': 'Anonymous', 'avatar': ''};

    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userData = userDoc.data() ?? {};

    final firstName = (userData['first_name'] as String?) ?? '';
    final lastName = (userData['last_name'] as String?) ?? '';
    String fullName = '$firstName $lastName'.trim();
    if (fullName.isEmpty) fullName = user.displayName ?? 'Anonymous';

    final avatarUrl = (userData['avatar_url'] as String?) ?? '';
    return {'name': fullName, 'avatar': avatarUrl};
  }

  // ---------------- COMMENT / REPLY ACTIONS ----------------
  Future<void> _submitComment() async {
    final user = _auth.currentUser;
    if (user == null) {
      await CrudModals.info(
        context,
        title: 'Login required',
        message: 'You must be logged in to comment.',
        buttonText: 'Okay',
      );
      return;
    }

    final commentText = _commentController.text.trim();
    if (commentText.isEmpty) return;

    try {
      final profile = await _currentUserProfile();

      await _firestore
          .collection('news')
          .doc(_newsId)
          .collection('comments')
          .add({
        'news_id': _newsId,
        'user_id': user.uid,
        'comment_text': commentText,
        'full_name': profile['name'],
        'avatar_url': profile['avatar'],
        'created_at_client': Timestamp.now(),
        'created_at': FieldValue.serverTimestamp(),
      });

      _commentController.clear();
    } catch (error) {
      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Comment failed',
        message: 'Failed to add comment: $error',
        buttonText: 'Okay',
      );
    }
  }

  Future<void> _toggleLikeComment(String commentId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final likeRef = _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('likes')
        .doc(user.uid);

    final snap = await likeRef.get();
    if (snap.exists) {
      await likeRef.delete();
    } else {
      await likeRef.set({'created_at': FieldValue.serverTimestamp()});
    }
  }

  Future<void> _toggleLikeReply(String commentId, String replyId) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final likeRef = _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('replies')
        .doc(replyId)
        .collection('likes')
        .doc(user.uid);

    final snap = await likeRef.get();
    if (snap.exists) {
      await likeRef.delete();
    } else {
      await likeRef.set({'created_at': FieldValue.serverTimestamp()});
    }
  }

  Future<void> _addReply(String commentId, String replyText) async {
    final user = _auth.currentUser;
    if (user == null) return;

    final text = replyText.trim();
    if (text.isEmpty) return;

    final profile = await _currentUserProfile();

    await _firestore
        .collection('news')
        .doc(_newsId)
        .collection('comments')
        .doc(commentId)
        .collection('replies')
        .add({
      'user_id': user.uid,
      'text': text,
      'author_name': profile['name'],
      'author_avatar': profile['avatar'],
      'created_at_client': Timestamp.now(),
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _showReplyModal(String commentId) async {
    final user = _auth.currentUser;
    if (user == null) {
      await CrudModals.info(
        context,
        title: 'Login required',
        message: 'You must be logged in to reply.',
        buttonText: 'Okay',
      );
      return;
    }

    final ctrl = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(Icons.reply_rounded, color: _accent),
                  SizedBox(width: 8),
                  Text(
                    'Reply',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'Write a reply…',
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _accent),
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Post'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );

    if (ok == true) {
      await _addReply(commentId, ctrl.text);
    }

    ctrl.dispose();
  }

  // ---------------- NEWS EDIT/DELETE ----------------
  void _navigateToEdit() async {
    final updatedNews = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditNewsView(
          newsData: widget.newsData,
          newsRepository: widget.newsRepository,
        ),
      ),
    );

    if (updatedNews != null) {
      setState(() {
        widget.newsData.clear();
        widget.newsData.addAll(updatedNews);
      });
    }
  }

  Future<void> _confirmDeleteNews({
    required bool isOwner,
    required bool isModeratorOrAdmin,
  }) async {
    final ok = await CrudModals.confirm(
      context,
      title: 'Delete this post?',
      message: _isCommunity && isOwner && !isModeratorOrAdmin
          ? 'This will permanently delete your community post.'
          : 'This will move it to Archive and remove it from News.',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      destructive: true,
      dismissible: true,
    );

    if (!ok || !mounted) return;

    setState(() => _isBusy = true);

    try {
      _showLoader('Deleting…');

      // ✅ USER (owner) community delete: DELETE DOC (no archive)
      if (isOwner && _isCommunity && !isModeratorOrAdmin) {
        await widget.newsRepository.deleteNewsDoc(_newsId);
      } else {
        // ✅ MOD/ADMIN: archive flow (requires moderator rules)
        await widget.newsRepository.archiveNews(_newsId);
      }

      await _hideLoader();
      if (!mounted) return;

      await CrudModals.success(
        context,
        title: 'Deleted',
        message: 'Done.',
        buttonText: 'Okay',
      );

      if (!mounted) return;
      Navigator.pop(context, {'deletedId': _newsId});
    } catch (e) {
      try {
        await _hideLoader();
      } catch (_) {}

      if (!mounted) return;
      await CrudModals.error(
        context,
        title: 'Delete failed',
        message: '$e',
        buttonText: 'Okay',
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  // ---------------- UI ----------------
  @override
  Widget build(BuildContext context) {
    final bool isOwner =
        currentUserId == (widget.newsData['user_id'] ?? '').toString();

    final bool isModeratorOrAdmin =
        (widget.newsData['viewer_is_privileged'] == true);

    // ✅ If you don’t pass viewer_is_privileged, still allow owner delete for community
    final bool canDelete = isOwner && _isCommunity || isModeratorOrAdmin;
    final bool canEdit = isOwner || isModeratorOrAdmin;

    return WillPopScope(
      onWillPop: () async => !_isBusy,
      child: Scaffold(
        backgroundColor: _pageBg,
        appBar: AppBar(
          title: Text(_isCommunity ? 'Post Details' : 'News Details'),
          centerTitle: true,
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          elevation: 0,
          actions: [
            if (canEdit || canDelete)
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert),
                onSelected: (value) {
                  if (value == 'edit') {
                    _navigateToEdit();
                  } else if (value == 'delete') {
                    _confirmDeleteNews(
                      isOwner: isOwner,
                      isModeratorOrAdmin: isModeratorOrAdmin,
                    );
                  }
                },
                itemBuilder: (context) => [
                  if (canEdit)
                    const PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: Icon(Icons.edit),
                        title: Text('Edit'),
                      ),
                    ),
                  if (canDelete)
                    const PopupMenuItem(
                      value: 'delete',
                      child: ListTile(
                        leading: Icon(Icons.delete, color: Colors.red),
                        title: Text('Delete'),
                      ),
                    ),
                ],
              ),
          ],
        ),
        body: _buildNewsContent(),
      ),
    );
  }

  // ---------------- EXISTING CONTENT BELOW (UNCHANGED) ----------------
  Widget _buildNewsContent() {
    final String title = (widget.newsData['title'] ?? "No Title").toString();
    final String subtitle = (widget.newsData['subtitle'] ?? "").toString();
    final String content =
        (widget.newsData['content'] ?? "No Content Available").toString();
    final String? imageUrl = widget.newsData['img_url'] as String?;

    final String formattedDate = formatDate(widget.newsData['created_at']);
    final String category =
        (widget.newsData['category_name'] ?? "Uncategorized").toString();

    final String authorName = (widget.newsData['author_name'] ??
            widget.newsData['full_name'] ??
            widget.newsData['posted_by'] ??
            'Campus Chronicles')
        .toString();

    final String authorAvatar = (widget.newsData['author_avatar'] ??
            widget.newsData['avatar_url'] ??
            '')
        .toString();

    final String description = subtitle.trim().isNotEmpty
        ? subtitle.trim()
        : (content.trim().length <= 140
            ? content.trim()
            : '${content.trim().substring(0, 140)}…');

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            children: [
              Container(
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: _accentSoft,
                              backgroundImage: authorAvatar.trim().isEmpty
                                  ? null
                                  : NetworkImage(authorAvatar),
                              child: authorAvatar.trim().isEmpty
                                  ? Text(
                                      authorName.isNotEmpty
                                          ? authorName[0].toUpperCase()
                                          : 'C',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        color: _accent,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          authorName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                            color: _textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _categoryPill(category),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    formattedDate,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: _textPrimary,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (description.isNotEmpty) const SizedBox.shrink(),
                          ],
                        ),
                      ),
                      if (imageUrl != null && imageUrl.trim().isNotEmpty)
                        _buildHeroImage(imageUrl),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Divider(height: 1, color: _cardBorder),
                            const SizedBox(height: 12),
                            Text(
                              content,
                              style: const TextStyle(
                                fontSize: 15.5,
                                height: 1.55,
                                color: _textBody,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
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
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: const [
                          Icon(Icons.forum_rounded, color: _accent, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Discussion',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: _accent,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _buildCommentSectionStream(), // ✅ FIXED HERE
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        _buildCommentInput(),
      ],
    );
  }

  Widget _buildHeroImage(String imageUrl) {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: Image.network(
        imageUrl,
        width: double.infinity,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            color: const Color(0xFFEDEEF3),
            child: const Center(child: CircularProgressIndicator()),
          );
        },
        errorBuilder: (context, error, stackTrace) => Container(
          color: const Color(0xFFEDEEF3),
          child: const Center(
            child: Icon(Icons.broken_image_outlined,
                size: 40, color: Color(0xFF9CA3AF)),
          ),
        ),
      ),
    );
  }

  Widget _categoryPill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: _accentSoft,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: _accent.withOpacity(0.22)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: _accent,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildCommentInput() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: _cardBorder)),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: "Write a comment...",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.0),
                    borderSide: const BorderSide(color: _cardBorder),
                  ),
                  filled: true,
                  fillColor: const Color(0xFFF3F4F6),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 44,
              width: 44,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: _accent,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  padding: EdgeInsets.zero,
                ),
                onPressed: _submitComment,
                child: const Icon(Icons.send_rounded,
                    color: Colors.white, size: 20),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- COMMENT UI (FIXED) ----------------
  Widget _buildCommentSectionStream() {
    final uid = _auth.currentUser?.uid;

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _commentsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }

        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'Failed to load comments.',
              style: TextStyle(
                color: _danger,
                fontWeight: FontWeight.w800,
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 10),
            child: Text(
              'No comments yet. Be the first to comment.',
              style: TextStyle(
                color: _textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          );
        }

        return ListView.separated(
          itemCount: docs.length,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          separatorBuilder: (_, __) => const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(height: 1, color: _cardBorder),
          ),
          itemBuilder: (context, index) {
            final doc = docs[index];
            final data = doc.data();
            final commentId = doc.id;

            final authorName =
                (data['full_name'] ?? data['author_name'] ?? 'Anonymous')
                    .toString();
            final authorAvatar = (data['avatar_url'] ?? '').toString();
            final text = (data['comment_text'] ?? '').toString();
            final createdAt = data['created_at_client'];

            return _commentTile(
              uid: uid,
              commentId: commentId,
              authorName: authorName,
              authorAvatar: authorAvatar,
              timeText: formatDate(createdAt),
              text: text,
            );
          },
        );
      },
    );
  }

  Widget _commentTile({
    required String? uid,
    required String commentId,
    required String authorName,
    required String authorAvatar,
    required String timeText,
    required String text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: _accentSoft,
              backgroundImage:
                  authorAvatar.trim().isEmpty ? null : NetworkImage(authorAvatar),
              child: authorAvatar.trim().isEmpty
                  ? Text(
                      authorName.isNotEmpty ? authorName[0].toUpperCase() : 'A',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: _accent,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          authorName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: _textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        timeText,
                        style: const TextStyle(
                          color: _textMuted,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    text,
                    style: const TextStyle(
                      color: _textBody,
                      fontWeight: FontWeight.w600,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      // Like button + count
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _commentLikesStream(commentId),
                        builder: (context, likeSnap) {
                          final likeCount = likeSnap.data?.docs.length ?? 0;

                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (uid == null)
                                IconButton(
                                  onPressed: null,
                                  icon: const Icon(Icons.favorite_border),
                                  iconSize: 20,
                                )
                              else
                                StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                                  stream: _commentUserLikeDoc(commentId, uid),
                                  builder: (context, userLikeSnap) {
                                    final isLiked =
                                        userLikeSnap.data?.exists == true;

                                    return IconButton(
                                      onPressed: () =>
                                          _toggleLikeComment(commentId),
                                      icon: Icon(
                                        isLiked
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        color: isLiked ? _accent : _textMuted,
                                      ),
                                      iconSize: 20,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                    );
                                  },
                                ),
                              const SizedBox(width: 6),
                              Text(
                                likeCount.toString(),
                                style: const TextStyle(
                                  color: _textMuted,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(width: 16),

                      // Reply button
                      TextButton.icon(
                        onPressed: () => _showReplyModal(commentId),
                        icon: const Icon(Icons.reply_rounded, size: 18),
                        label: const Text('Reply'),
                        style: TextButton.styleFrom(
                          foregroundColor: _accent,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          textStyle: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),

                  // Replies (thread)
                  const SizedBox(height: 8),
                  _repliesThread(commentId, uid),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _repliesThread(String commentId, String? uid) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _repliesStream(commentId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final replies = snapshot.data!.docs;
        if (replies.isEmpty) return const SizedBox.shrink();

        return Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Column(
            children: replies.map((r) {
              final data = r.data();
              final replyId = r.id;

              final name = (data['author_name'] ?? 'Anonymous').toString();
              final avatar = (data['author_avatar'] ?? '').toString();
              final text = (data['text'] ?? '').toString();
              final timeText = formatDate(data['created_at_client']);

              return Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _replyTile(
                  uid: uid,
                  commentId: commentId,
                  replyId: replyId,
                  authorName: name,
                  authorAvatar: avatar,
                  timeText: timeText,
                  text: text,
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _replyTile({
    required String? uid,
    required String commentId,
    required String replyId,
    required String authorName,
    required String authorAvatar,
    required String timeText,
    required String text,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder),
      ),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: _accentSoft,
            backgroundImage:
                authorAvatar.trim().isEmpty ? null : NetworkImage(authorAvatar),
            child: authorAvatar.trim().isEmpty
                ? Text(
                    authorName.isNotEmpty ? authorName[0].toUpperCase() : 'A',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      color: _accent,
                      fontSize: 12,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        authorName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: _textPrimary,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      timeText,
                      style: const TextStyle(
                        color: _textMuted,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  text,
                  style: const TextStyle(
                    color: _textBody,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _replyLikesStream(commentId, replyId),
                  builder: (context, likeSnap) {
                    final likeCount = likeSnap.data?.docs.length ?? 0;

                    return Row(
                      children: [
                        if (uid == null)
                          const Icon(Icons.favorite_border,
                              size: 18, color: _textMuted)
                        else
                          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                            stream: _replyUserLikeDoc(commentId, replyId, uid),
                            builder: (context, userLikeSnap) {
                              final isLiked =
                                  userLikeSnap.data?.exists == true;
                              return InkWell(
                                onTap: () =>
                                    _toggleLikeReply(commentId, replyId),
                                child: Icon(
                                  isLiked
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  size: 18,
                                  color: isLiked ? _accent : _textMuted,
                                ),
                              );
                            },
                          ),
                        const SizedBox(width: 6),
                        Text(
                          likeCount.toString(),
                          style: const TextStyle(
                            color: _textMuted,
                            fontWeight: FontWeight.w800,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
