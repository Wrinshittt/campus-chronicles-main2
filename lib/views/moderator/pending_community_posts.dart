import 'package:campus_chronicles/services/push_notifications_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class PendingCommunityPostsPage extends StatelessWidget {
  const PendingCommunityPostsPage({super.key});

  static const String communityName = 'Community';

  // Theme
  static const Color _bg = Color(0xFFF6F7FB);
  static const Color _cardBorder = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);
  static const Color _textBody = Color(0xFF374151);

  static const Color _accent = Color(0xFFB71C1C); // deep red
  static const Color _accentSoft = Color(0xFFFFE4E6); // soft red background

  // ✅ renamed to avoid conflict with _approve() and _reject() functions
  static const Color _approveColor = Color(0xFF34A853);
  static const Color _rejectColor = Color(0xFFEA4335);

  DateTime _parseCreatedAt(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime.now();
    return DateTime.now();
  }

  // ✅ Facebook-like time:
  // < 24h => 10s / 5m / 2h ago
  // >= 24h => Dec 18, 2025 • 6:09 PM
  String _formatSmartTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    // If device/server mismatch makes dt look in the future, just show full date.
    if (diff.isNegative) {
      return DateFormat('MMM d, yyyy • h:mm a').format(dt);
    }

    if (diff.inSeconds < 60) return '${diff.inSeconds}s ago';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';

    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  Future<void> _approve(BuildContext context, DocumentReference ref) async {
    await ref.update({
      'status': 'approved',
      'approved_at': FieldValue.serverTimestamp(),
      'approved_by': 'moderator', // better: uid
      'rejected_at': null,
      'rejected_by': null,
      'rejection_reason': null,
    });

    await NotificationService.instance.createStaffNotification(
      title: 'Post Approved',
      message: 'A community post was approved.',
      type: 'approval',
      data: {'news_id': ref.id},
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Approved')),
      );
    }
  }

  Future<void> _reject(BuildContext context, DocumentReference ref) async {
    await ref.update({
      'status': 'rejected',
      'rejected_at': FieldValue.serverTimestamp(),
      'rejected_by': 'moderator', // better: uid
    });

    await NotificationService.instance.createStaffNotification(
      title: 'Post Rejected',
      message: 'A community post was rejected.',
      type: 'rejection',
      data: {'news_id': ref.id},
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rejected')),
      );
    }
  }

  Widget _actionChip({
    required String text,
    required Color bg,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return Expanded(
      child: SizedBox(
        height: 44,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: bg,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          onPressed: onPressed,
          icon: Icon(icon, size: 18),
          label: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ),
    );
  }

  void _openDetailsSheet(
    BuildContext context, {
    required DocumentReference ref,
    required Map<String, dynamic> data,
  }) {
    final title = (data['title'] ?? '').toString().trim();
    final author =
        (data['author_name'] ?? data['user_id'] ?? 'Unknown').toString();
    final content = (data['content'] ?? '').toString();
    final imgUrl = (data['img_url'] ?? '').toString().trim();

    final createdAt = _parseCreatedAt(data['created_at']);
    final dateText = _formatSmartTime(createdAt);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: _bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.88,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          builder: (_, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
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
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Header
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: _accentSoft,
                              child: Text(
                                author.isNotEmpty
                                    ? author[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: _accent,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    author,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: _textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    dateText,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: _textMuted,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: _accentSoft,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: _accent.withOpacity(0.22),
                                ),
                              ),
                              child: const Text(
                                'Pending',
                                style: TextStyle(
                                  color: _accent,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 12),

                        // Title
                        Text(
                          title.isEmpty ? 'Untitled post' : title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                            color: _textPrimary,
                          ),
                        ),

                        const SizedBox(height: 10),

                        // Image (only if exists)
                        if (imgUrl.isNotEmpty) ...[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AspectRatio(
                              aspectRatio: 16 / 9,
                              child: Image.network(
                                imgUrl,
                                fit: BoxFit.cover,
                                loadingBuilder: (c, child, p) {
                                  if (p == null) return child;
                                  return Container(
                                    color: const Color(0xFFEDEEF3),
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  );
                                },
                                errorBuilder: (_, __, ___) => Container(
                                  color: const Color(0xFFEDEEF3),
                                  child: const Center(
                                    child: Icon(
                                      Icons.image_not_supported_outlined,
                                      size: 30,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],

                        // Content
                        Text(
                          content.isEmpty ? '(No content)' : content,
                          style: const TextStyle(
                            color: _textBody,
                            height: 1.45,
                            fontWeight: FontWeight.w600,
                          ),
                        ),

                        const SizedBox(height: 14),

                        Row(
                          children: [
                            _actionChip(
                              text: 'Approve',
                              bg: _approveColor,
                              icon: Icons.check_rounded,
                              onPressed: () {
                                _approve(ctx, ref).then((_) {
                                  if (ctx.mounted) Navigator.pop(ctx);
                                });
                              },
                            ),
                            const SizedBox(width: 10),
                            _actionChip(
                              text: 'Reject',
                              bg: _rejectColor,
                              icon: Icons.close_rounded,
                              onPressed: () {
                                _reject(ctx, ref).then((_) {
                                  if (ctx.mounted) Navigator.pop(ctx);
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;

    final stream = firestore
        .collection('news')
        .where('status', isEqualTo: 'pending')
        .where('category_name', isEqualTo: communityName)
        .orderBy('created_at', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Pending Community Posts'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: stream,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No pending posts.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data() as Map<String, dynamic>;

              final title = (data['title'] ?? '').toString().trim();
              final author =
                  (data['author_name'] ?? data['user_id'] ?? 'Unknown')
                      .toString();
              final content = (data['content'] ?? '').toString();
              final imgUrl = (data['img_url'] ?? '').toString().trim();

              final createdAt = _parseCreatedAt(data['created_at']);
              final dateText = _formatSmartTime(createdAt);

              return InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => _openDetailsSheet(
                  context,
                  ref: doc.reference,
                  data: data,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _cardBorder),
                    boxShadow: const [
                      BoxShadow(
                        blurRadius: 14,
                        offset: Offset(0, 6),
                        color: Color(0x0F000000),
                      ),
                    ],
                  ),
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // author + time + pending pill
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: _accentSoft,
                            child: Text(
                              author.isNotEmpty ? author[0].toUpperCase() : '?',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: _accent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  author,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14.5,
                                    color: _textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  dateText,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _textMuted,
                                    fontSize: 12.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: _accentSoft,
                              borderRadius: BorderRadius.circular(999),
                              border:
                                  Border.all(color: _accent.withOpacity(0.22)),
                            ),
                            child: const Text(
                              'Pending',
                              style: TextStyle(
                                color: _accent,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 10),

                      Text(
                        title.isEmpty ? 'Untitled post' : title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 16,
                          color: _textPrimary,
                        ),
                      ),

                      const SizedBox(height: 8),

                      if (imgUrl.isNotEmpty)
                        Row(
                          children: const [
                            Icon(Icons.image_outlined,
                                size: 16, color: _textMuted),
                            SizedBox(width: 6),
                            Text(
                              'Includes photo',
                              style: TextStyle(
                                color: _textMuted,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),

                      if (imgUrl.isNotEmpty) const SizedBox(height: 8),

                      Text(
                        content,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: _textBody,
                          height: 1.35,
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 12),

                      Row(
                        children: [
                          _actionChip(
                            text: 'Approve',
                            bg: _approveColor,
                            icon: Icons.check_rounded,
                            onPressed: () => _approve(context, doc.reference),
                          ),
                          const SizedBox(width: 10),
                          _actionChip(
                            text: 'Reject',
                            bg: _rejectColor,
                            icon: Icons.close_rounded,
                            onPressed: () => _reject(context, doc.reference),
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
      ),
    );
  }
}
