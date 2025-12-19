import 'package:campus_chronicles/components/modalshit.dart';
import 'package:campus_chronicles/repository/news_repository.dart';
import 'package:campus_chronicles/views/news_info_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NewsList extends StatefulWidget {
  final int? categoryId;

  /// ✅ NEW: use this if you want to filter by category_name (e.g., "Community")
  final String? categoryName;

  final bool isPrivileged;

  /// If provided, forces a single status only ("approved", "pending", etc.)
  final String? statusFilter;

  final List<int> excludeCategoryIds;
  final Future<void> Function()? onReturnFromDetails;

  /// If true AND isPrivileged, show approved + pending
  final bool includePendingForPrivileged;

  const NewsList({
    super.key,
    this.categoryId,
    this.categoryName,
    this.isPrivileged = false,
    this.statusFilter,
    this.excludeCategoryIds = const [],
    this.onReturnFromDetails,
    this.includePendingForPrivileged = false,
  });

  @override
  State<NewsList> createState() => NewsListState();
}

class NewsListState extends State<NewsList> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NewsRepository _newsRepository = NewsRepository();

  static const Color _accentRed = Color(0xFFC62828);
  static const Color _softRedBg = Color(0xFFFFEBEE);
  static const Color _pageBg = Color(0xFFF6F7FB);
  static const Color _textDark = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);

  String _smartTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.isNegative) {
      return DateFormat('MMM d, yyyy • h:mm a').format(dt);
    }
    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';

    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  void fetchNews() {
    if (mounted) setState(() {});
  }

  int? _parseCategoryId(dynamic rawId) {
    if (rawId == null) return null;
    if (rawId is int) return rawId;
    return int.tryParse(rawId.toString());
  }

  DateTime _parseCreatedAt(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  Query _buildQuery() {
    Query q = _firestore.collection('news');

    // ✅ Category filter by ID (if supplied)
    if (widget.categoryId != null) {
      q = q.where('category_id', isEqualTo: widget.categoryId);
    }

    // ✅ Category filter by NAME (if supplied) — THIS FIXES YOUR ISSUE
    final cn = widget.categoryName?.trim();
    if (cn != null && cn.isNotEmpty) {
      q = q.where('category_name', isEqualTo: cn);
    }

    // ✅ Status logic
    final sf = widget.statusFilter?.trim();
    if (sf != null && sf.isNotEmpty) {
      q = q.where('status', isEqualTo: sf);
    } else if (widget.includePendingForPrivileged && widget.isPrivileged) {
      q = q.where('status', whereIn: const ['approved', 'pending']);
    } else {
      q = q.where('status', isEqualTo: 'approved');
    }

    q = q.orderBy('created_at', descending: true);
    return q;
  }

  Future<void> _openDetails(Map<String, dynamic> newsData) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NewsInfoView(
          newsData: newsData,
          newsRepository: _newsRepository,
        ),
      ),
    );

    if (widget.onReturnFromDetails != null) {
      await widget.onReturnFromDetails!();
    } else {
      fetchNews();
    }
  }

  Future<void> _showReportModal(
    BuildContext context,
    Map<String, dynamic> newsData,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      if (!context.mounted) return;
      await CrudModals.error(
        context,
        title: 'Not logged in',
        message: 'You must be logged in to report a post.',
        buttonText: 'Okay',
      );
      return;
    }

    final reasons = <String>[
      'Spam',
      'Harassment / Bullying',
      'Hate speech',
      'False information',
      'Nudity / Sexual content',
      'Violence / Dangerous acts',
      'Other',
    ];

    String selected = reasons.first;
    final detailsCtrl = TextEditingController();

    try {
      final result = await showModalBottomSheet<bool>(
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
                const Text('Report post',
                    style:
                        TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                const SizedBox(height: 10),
                const Text('What’s the problem?',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                StatefulBuilder(
                  builder: (ctx, setModalState) {
                    return DropdownButtonFormField<String>(
                      value: selected,
                      items: reasons
                          .map(
                              (r) => DropdownMenuItem(value: r, child: Text(r)))
                          .toList(),
                      onChanged: (v) =>
                          setModalState(() => selected = v ?? reasons.first),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: detailsCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Additional details (optional)',
                    border: OutlineInputBorder(),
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
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Submit'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );

      if (result != true) return;
      if (!context.mounted) return;

      final postId = (newsData['id'] ?? '').toString().trim();
      if (postId.isEmpty) {
        await CrudModals.error(
          context,
          title: 'Failed',
          message: 'Missing post ID. Cannot submit report.',
          buttonText: 'Okay',
        );
        return;
      }

      final postAuthor = (newsData['author_name'] ?? '').toString();
      final categoryId = newsData['category_id'];

      final reportDocId = '${postId}_$uid';
      await _firestore.collection('reports').doc(reportDocId).set({
        'news_id': postId,
        'reporter_uid': uid,
        'reason': selected,
        'details': detailsCtrl.text.trim(),
        'status': 'open',
        'created_at': FieldValue.serverTimestamp(),
        'post_author_name': postAuthor,
        'post_category_id': categoryId,
        'updated_at': FieldValue.serverTimestamp(),
        'action': '',
      });

      await _firestore.collection('staff_notifications').doc(reportDocId).set({
        'type': 'report_new',
        'title': 'New Post Report',
        'message': 'A post was reported: $selected',
        'created_at': FieldValue.serverTimestamp(),
        'reporter_uid': uid,
        'data': {
          'news_id': postId,
          'report_id': reportDocId,
          'reporter_uid': uid,
          'reason': selected,
        },
      });

      if (!context.mounted) return;
      await CrudModals.success(
        context,
        title: 'Submitted',
        message: 'Report submitted. Thank you.',
        buttonText: 'Okay',
      );
    } catch (e) {
      if (!context.mounted) return;
      await CrudModals.error(
        context,
        title: 'Failed to submit report',
        message: '$e',
        buttonText: 'Okay',
      );
    } finally {
      detailsCtrl.dispose();
    }
  }

  Widget _facebookStylePostCard({
    required Map<String, dynamic> newsData,
    required String postId,
    required String authorName,
    required String authorAvatar,
    required String title,
    required String description,
    required String imgUrl,
    required DateTime createdAt,
  }) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final createdText = _smartTime(createdAt);

    final likesCol =
        _firestore.collection('news').doc(postId).collection('likes');
    final userLikeDoc = (uid == null) ? null : likesCol.doc(uid);

    final status = (newsData['status'] ?? '').toString().toLowerCase();
    final isPending = status == 'pending';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _accentRed.withOpacity(0.18)),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            offset: Offset(0, 4),
            color: Color(0x0A000000),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () => _openDetails(newsData),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 8, 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: const Color(0xFFEDEEF3),
                      backgroundImage: authorAvatar.trim().isEmpty
                          ? null
                          : NetworkImage(authorAvatar),
                      child: authorAvatar.trim().isEmpty
                          ? Text(
                              authorName.isNotEmpty
                                  ? authorName[0].toUpperCase()
                                  : '?',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w900),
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
                                  authorName.isEmpty ? 'Unknown' : authorName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 15.5,
                                    color: _textDark,
                                  ),
                                ),
                              ),
                              if (widget.isPrivileged && isPending)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: _softRedBg,
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: _accentRed.withOpacity(0.25),
                                    ),
                                  ),
                                  child: const Text(
                                    'PENDING',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 11,
                                      color: _accentRed,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            createdText,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                              color: _textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz_rounded,
                          color: _accentRed),
                      onSelected: (value) {
                        if (value == 'report') {
                          Future.microtask(
                              () => _showReportModal(context, newsData));
                        }
                      },
                      itemBuilder: (context) => const [
                        PopupMenuItem(
                            value: 'report', child: Text('Report post')),
                      ],
                    ),
                  ],
                ),
              ),
              if (title.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                      color: Color(0xFF111827),
                      height: 1.2,
                    ),
                  ),
                ),
              if (description.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Text(
                    description,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF374151),
                      fontWeight: FontWeight.w500,
                      height: 1.35,
                      fontSize: 14,
                    ),
                  ),
                ),
              if (imgUrl.trim().isNotEmpty)
                InkWell(
                  onTap: () => _openDetails(newsData),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Image.network(
                      imgUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(
                        color: const Color(0xFFEDEEF3),
                        child: const Center(
                          child: Icon(Icons.image_not_supported_outlined),
                        ),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  children: [
                    StreamBuilder<QuerySnapshot>(
                      stream: likesCol.snapshots(),
                      builder: (context, snap) {
                        final count = snap.data?.docs.length ?? 0;
                        if (count == 0) return const SizedBox.shrink();
                        return Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '$count like${count == 1 ? '' : 's'}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _textMuted,
                              fontSize: 12.5,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    Divider(height: 1, color: _accentRed.withOpacity(0.15)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: StreamBuilder<DocumentSnapshot>(
                            stream: (userLikeDoc == null)
                                ? const Stream.empty()
                                : userLikeDoc.snapshots(),
                            builder: (context, snap) {
                              final liked = snap.data?.exists ?? false;

                              return TextButton.icon(
                                onPressed: uid == null
                                    ? null
                                    : () async {
                                        final ref = userLikeDoc!;
                                        final exists = (await ref.get()).exists;
                                        if (exists) {
                                          await ref.delete();
                                        } else {
                                          await ref.set({
                                            'created_at':
                                                FieldValue.serverTimestamp(),
                                          });
                                        }
                                      },
                                icon: Icon(
                                  liked
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  size: 18,
                                ),
                                label: const Text('Like'),
                                style: TextButton.styleFrom(
                                  foregroundColor: liked
                                      ? _accentRed
                                      : const Color(0xFF374151),
                                  textStyle: const TextStyle(
                                      fontWeight: FontWeight.w900),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  backgroundColor:
                                      liked ? _softRedBg : Colors.transparent,
                                ),
                              );
                            },
                          ),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            onPressed: () => _openDetails(newsData),
                            icon: const Icon(Icons.chat_bubble_outline_rounded,
                                size: 18),
                            label: const Text('Comment'),
                            style: TextButton.styleFrom(
                              foregroundColor: _accentRed,
                              textStyle:
                                  const TextStyle(fontWeight: FontWeight.w900),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _buildQuery();

    return Container(
      color: _pageBg,
      child: StreamBuilder<QuerySnapshot>(
        stream: query.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('❌ Error fetching news: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          // excludeCategoryIds is client-side only
          final excluded = widget.excludeCategoryIds.toSet();
          final docs = snap.data!.docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            final cid = _parseCategoryId(data['category_id']);
            return cid == null ? true : !excluded.contains(cid);
          }).toList();

          if (docs.isEmpty) {
            return const Center(child: Text('No posts found.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;
              final newsData = <String, dynamic>{...data, 'id': doc.id};

              final authorName = (data['author_name'] ?? 'Unknown').toString();
              final authorAvatar = (data['author_avatar'] ?? '').toString();
              final title = (data['title'] ?? '').toString();
              final content = (data['content'] ?? '').toString();
              final imgUrl = (data['img_url'] ?? '').toString();
              final createdAt = _parseCreatedAt(data['created_at']);

              return _facebookStylePostCard(
                newsData: newsData,
                postId: doc.id,
                authorName: authorName,
                authorAvatar: authorAvatar,
                title: title,
                description: content,
                imgUrl: imgUrl,
                createdAt: createdAt,
              );
            },
          );
        },
      ),
    );
  }
}
