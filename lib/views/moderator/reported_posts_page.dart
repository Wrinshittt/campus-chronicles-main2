import 'package:campus_chronicles/repository/news_repository.dart';
import 'package:campus_chronicles/services/push_notifications_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ReportedPostsPage extends StatefulWidget {
  final bool isAdmin;
  final bool isModerator;

  const ReportedPostsPage({
    super.key,
    this.isAdmin = false,
    this.isModerator = false,
  });

  @override
  State<ReportedPostsPage> createState() => _ReportedPostsPageState();
}

class _ReportedPostsPageState extends State<ReportedPostsPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NewsRepository _newsRepository = NewsRepository();

  bool get _isPrivileged => widget.isAdmin || widget.isModerator;

  // ---- THEME CONSTANTS ----
  static const Color _bg = Color(0xFFF6F7FB);
  static const Color _cardBorder = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF667085);

  // ---------------- SMART TIME ----------------
  DateTime _parseAnyDate(dynamic raw) {
    if (raw == null) return DateTime.now();
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  String _smartTime(dynamic raw) {
    final dt = _parseAnyDate(raw);
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.isNegative) {
      return DateFormat('MMM d, yyyy • h:mm a').format(dt);
    }

    if (diff.inSeconds < 60) {
      final s = diff.inSeconds;
      return '$s sec${s == 1 ? '' : 's'} ago';
    }
    if (diff.inMinutes < 60) {
      final m = diff.inMinutes;
      return '$m min${m == 1 ? '' : 's'} ago';
    }
    if (diff.inHours < 24) {
      final h = diff.inHours;
      return '$h hr${h == 1 ? '' : 's'} ago';
    }

    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  // ---------------- ACTIONS ----------------
  Future<void> _updateReportStatus(
    String reportId,
    String status, {
    required String newsId,
  }) async {
    // store explicit timestamps per action
    final updates = <String, dynamic>{
      'status': status,
      'updated_at': FieldValue.serverTimestamp(),
    };

    if (status == 'reviewed') {
      updates['reviewed_at'] = FieldValue.serverTimestamp();
    }
    if (status == 'dismissed') {
      updates['dismissed_at'] = FieldValue.serverTimestamp();
    }

    await _firestore.collection('reports').doc(reportId).update(updates);

    await NotificationService.instance.createStaffNotification(
      title: 'Report Updated',
      message: 'A report was marked "$status".',
      type: 'report_update',
      data: {'report_id': reportId, 'news_id': newsId, 'status': status},
    );
  }

  /// helper to safely commit big updates in chunks
  Future<void> _commitInChunks(List<WriteBatch> batches) async {
    for (final b in batches) {
      await b.commit();
    }
  }

  Future<void> _takeDownPostAndActionReport({
    required String reportId,
    required String newsId,
  }) async {
    // We'll potentially update many docs, so chunk batches (Firestore limit ~500 writes per batch)
    final List<WriteBatch> batches = [];
    WriteBatch batch = _firestore.batch();
    int writes = 0;

    void addWrite(void Function(WriteBatch b) op) {
      op(batch);
      writes += 1;
      if (writes >= 450) {
        batches.add(batch);
        batch = _firestore.batch();
        writes = 0;
      }
    }

    final postRef = _firestore.collection('news').doc(newsId);
    final reportRef = _firestore.collection('reports').doc(reportId);

    // 1) Remove post
    addWrite((b) {
      b.update(postRef, {
        'status': 'removed',
        'removed_at': FieldValue.serverTimestamp(),
      });
    });

    // 2) Action THIS report
    addWrite((b) {
      b.update(reportRef, {
        'status': 'actioned',
        'action': 'post_removed',
        'updated_at': FieldValue.serverTimestamp(),
        'actioned_at': FieldValue.serverTimestamp(),
      });
    });

    // 3) AUTO-DISMISS all other reports for the same post
    final othersSnap = await _firestore
        .collection('reports')
        .where('news_id', isEqualTo: newsId)
        .where('status', whereIn: ['open', 'reviewed']).get();

    for (final doc in othersSnap.docs) {
      if (doc.id == reportId) continue;

      addWrite((b) {
        b.update(doc.reference, {
          'status': 'dismissed',
          'dismiss_reason': 'post_removed',
          'updated_at': FieldValue.serverTimestamp(),
          'dismissed_at': FieldValue.serverTimestamp(),
        });
      });
    }

    // finalize last batch
    batches.add(batch);

    await _commitInChunks(batches);

    await NotificationService.instance.createStaffNotification(
      title: 'Post Taken Down',
      message:
          'A reported post was removed. Other reports for the same post were auto-dismissed.',
      type: 'takedown',
      data: {'report_id': reportId, 'news_id': newsId},
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Post taken down. Other reports for this post were auto-dismissed.',
          ),
        ),
      );
    }
  }

  // ---------------- STATUS UI ----------------
  Color _statusColor(String s) {
    switch (s) {
      case 'open':
        return const Color(0xFFB42318);
      case 'reviewed':
        return const Color(0xFF175CD3);
      case 'dismissed':
        return const Color(0xFF667085);
      case 'actioned':
        return const Color(0xFF027A48);
      default:
        return const Color(0xFF667085);
    }
  }

  String _tabEmptyText(String status) {
    switch (status) {
      case 'open':
        return 'No open reports.';
      case 'reviewed':
        return 'No reviewed reports.';
      case 'actioned':
        return 'No taken down reports.';
      default:
        return 'No reports.';
    }
  }

  String _statusTimeLabel(String status) {
    switch (status) {
      case 'open':
        return 'Reported';
      case 'reviewed':
        return 'Reviewed';
      case 'actioned':
        return 'Taken down';
      default:
        return 'Updated';
    }
  }

  dynamic _statusTimeValue(String status, Map<String, dynamic> reportData) {
    if (status == 'reviewed') {
      return reportData['reviewed_at'] ?? reportData['updated_at'];
    }
    if (status == 'actioned') {
      return reportData['actioned_at'] ?? reportData['updated_at'];
    }
    if (status == 'open') return reportData['created_at'];
    return reportData['updated_at'] ?? reportData['created_at'];
  }

  // ---------------- DETAILS SHEET ----------------
  Future<void> _openPostDetailsSheet(
      BuildContext context, String newsId) async {
    final snap = await _firestore.collection('news').doc(newsId).get();
    if (!snap.exists) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Post not found (maybe deleted).')),
        );
      }
      return;
    }

    final data = snap.data() as Map<String, dynamic>;

    final title = (data['title'] ?? '').toString().trim();
    final subtitle = (data['subtitle'] ?? '').toString().trim();
    final content = (data['content'] ?? '').toString();
    final imgUrl = (data['img_url'] ?? '').toString().trim();

    final authorName = (data['author_name'] ??
            data['full_name'] ??
            data['posted_by'] ??
            'Campus Chronicles')
        .toString();
    final authorAvatar =
        (data['author_avatar'] ?? data['avatar_url'] ?? '').toString();

    final createdAtRaw = data['created_at'] ?? data['created_at_client'];
    final timeText = _smartTime(createdAtRaw);

    final category = (data['category_name'] ?? 'Uncategorized').toString();

    final description = subtitle.isNotEmpty
        ? subtitle
        : (content.trim().length <= 160
            ? content.trim()
            : '${content.trim().substring(0, 160)}…');

    if (!mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          minChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (_, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 5,
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(6, 0, 6, 10),
                    child: Text(
                      'Details',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF111827),
                      ),
                    ),
                  ),
                  _postDetailsCard(
                    title: title,
                    description: description,
                    content: content,
                    imgUrl: imgUrl,
                    authorName: authorName,
                    authorAvatar: authorAvatar,
                    timeText: timeText,
                    category: category,
                  ),
                  const SizedBox(height: 12),
                  _discussionPreviewCard(newsId: newsId),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _postDetailsCard({
    required String title,
    required String description,
    required String content,
    required String imgUrl,
    required String authorName,
    required String authorAvatar,
    required String timeText,
    required String category,
  }) {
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
                    backgroundColor: const Color(0xFFFFE4E6),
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
                              color: Color(0xFFB71C1C),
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
                            _pill(
                              text: category,
                              color: const Color(0xFFB71C1C),
                              bg: const Color(0xFFFFE4E6),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          timeText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (title.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _textPrimary,
                    height: 1.15,
                  ),
                ),
              ),
            if (description.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: Text(
                  description,
                  style: const TextStyle(
                    fontSize: 14.2,
                    color: Color(0xFF374151),
                    height: 1.35,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            if (imgUrl.trim().isNotEmpty)
              AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  imgUrl,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, p) {
                    if (p == null) return child;
                    return Container(
                      color: const Color(0xFFEDEEF3),
                      child: const Center(child: CircularProgressIndicator()),
                    );
                  },
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFEDEEF3),
                    child: const Center(
                      child: Icon(Icons.broken_image_outlined,
                          size: 40, color: Color(0xFF9CA3AF)),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(height: 1, color: _cardBorder),
                  const SizedBox(height: 12),
                  Text(
                    content.isEmpty ? '(No content)' : content,
                    style: const TextStyle(
                      fontSize: 15.5,
                      height: 1.55,
                      color: Color(0xFF374151),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _discussionPreviewCard({required String newsId}) {
    final commentsQuery = _firestore
        .collection('news')
        .doc(newsId)
        .collection('comments')
        .orderBy('created_at_client', descending: true)
        .limit(6);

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
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.forum_rounded, color: Color(0xFFB71C1C), size: 18),
                SizedBox(width: 8),
                Text(
                  'Discussion',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFFB71C1C),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: commentsQuery.snapshots(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Text(
                    'Failed to load discussion.',
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w600,
                    ),
                  );
                }
                if (!snap.hasData) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                final docs = snap.data!.docs;
                if (docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Center(
                      child: Text(
                        'No comments yet.',
                        style: TextStyle(
                          color: Color(0xFF6B7280),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }

                return Column(
                  children: docs.map((d) {
                    final c = d.data();
                    final name = (c['full_name'] ?? 'Anonymous').toString();
                    final text = (c['comment_text'] ?? '').toString();
                    final ts = c['created_at'] ?? c['created_at_client'];
                    final when = _smartTime(ts);

                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: _cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13.5,
                                    color: _textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                when,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: _textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF374151),
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _pill({
    required String text,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w900,
          fontSize: 12,
        ),
      ),
    );
  }

  // ---------------- LIST PER TAB ----------------
  Widget _buildReportsList({required String status}) {
    Query query =
        _firestore.collection('reports').where('status', isEqualTo: status);

    // order per tab (descending)
    if (status == 'actioned') {
      query = query.orderBy('actioned_at', descending: true);
    } else if (status == 'reviewed') {
      query = query.orderBy('reviewed_at', descending: true);
    } else {
      query = query.orderBy('created_at', descending: true);
    }

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snap.data!.docs;
        if (docs.isEmpty) return Center(child: Text(_tabEmptyText(status)));

        return ListView.separated(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            final doc = docs[i];
            final data = doc.data() as Map<String, dynamic>;

            final reportId = doc.id;
            final newsId = (data['news_id'] ?? '').toString();
            final reason = (data['reason'] ?? '').toString();
            final details = (data['details'] ?? '').toString();
            final reporter = (data['reporter_uid'] ?? '').toString();

            final mainTimeRaw = _statusTimeValue(status, data);
            final mainTimeText = _smartTime(mainTimeRaw);
            final reportedText = _smartTime(data['created_at']);

            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _cardBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            reason.isEmpty ? 'Report' : reason,
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15.5,
                              color: _textPrimary,
                            ),
                          ),
                        ),
                        _pill(
                          text: status,
                          color: _statusColor(status),
                          bg: _statusColor(status).withOpacity(0.10),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${_statusTimeLabel(status)}: $mainTimeText',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                    if (status != 'open') ...[
                      const SizedBox(height: 4),
                      Text(
                        'Reported: $reportedText',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF98A2B3),
                          fontSize: 12.0,
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Text(
                      'Post ID: $newsId',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF344054),
                        fontSize: 12.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Reporter: $reporter',
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _textMuted,
                        fontSize: 12.5,
                      ),
                    ),
                    if (details.trim().isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        details,
                        style: const TextStyle(
                          color: Color(0xFF344054),
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    const Divider(height: 1),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: newsId.isEmpty
                              ? null
                              : () => _openPostDetailsSheet(context, newsId),
                          icon: const Icon(Icons.open_in_new_rounded),
                          label: const Text('View details'),
                        ),
                        if (status == 'open')
                          OutlinedButton(
                            onPressed: () => _updateReportStatus(
                              reportId,
                              'reviewed',
                              newsId: newsId,
                            ),
                            child: const Text('Mark reviewed'),
                          ),
                        if (status != 'actioned')
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                              foregroundColor: Colors.white,
                            ),
                            onPressed: (newsId.isEmpty)
                                ? null
                                : () async {
                                    final ok = await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title:
                                            const Text('Take down this post?'),
                                        content: const Text(
                                          'This will set the post status to "removed", mark this report as "actioned", and auto-dismiss other reports for the same post.',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('Cancel'),
                                          ),
                                          FilledButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('Confirm'),
                                          ),
                                        ],
                                      ),
                                    );

                                    if (ok == true) {
                                      await _takeDownPostAndActionReport(
                                        reportId: reportId,
                                        newsId: newsId,
                                      );
                                    }
                                  },
                            icon: const Icon(Icons.delete_forever_rounded),
                            label: const Text('Take down'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ---------------- MAIN ----------------
  @override
  Widget build(BuildContext context) {
    if (!_isPrivileged) {
      return const Scaffold(body: Center(child: Text('Not authorized.')));
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          title: const Text('Reported Posts'),
          centerTitle: true,
          backgroundColor: Colors.red[800],
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Open'),
              Tab(text: 'Reviewed'),
              Tab(text: 'Taken down'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildReportsList(status: 'open'),
            _buildReportsList(status: 'reviewed'),
            _buildReportsList(status: 'actioned'),
          ],
        ),
      ),
    );
  }
}
