import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class NotificationsPage extends StatelessWidget {
  final bool isAdmin;
  final bool isModerator;

  const NotificationsPage({
    super.key,
    this.isAdmin = false,
    this.isModerator = false,
  });

  static const Color _bg = Color(0xFFF6F7FB);
  static const Color _border = Color(0xFFE7E7EF);
  static const Color _textPrimary = Color(0xFF111827);
  static const Color _textMuted = Color(0xFF6B7280);

  bool get _isPrivileged => isAdmin || isModerator;

  String _format(dynamic raw) {
    DateTime dt = DateTime.now();
    if (raw is Timestamp) dt = raw.toDate();
    return DateFormat('MMM d, yyyy • h:mm a').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final user = fb.FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
      ),
      body: (user == null)
          ? const Center(child: Text('Please login to view notifications.'))
          : (!_isPrivileged)
              ? const Center(child: Text('Not authorized.'))
              : StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('staff_notifications')
                      .orderBy('created_at', descending: true)
                      .snapshots(),
                  builder: (context, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    if (snap.hasError) {
                      return Center(child: Text('Error: ${snap.error}'));
                    }

                    final docs = snap.data?.docs ?? [];
                    if (docs.isEmpty) {
                      return const Center(child: Text('No notifications yet.'));
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.all(12),
                      itemCount: docs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, i) {
                        final d = docs[i];
                        final data = d.data() as Map<String, dynamic>;

                        final title =
                            (data['title'] ?? 'Notification').toString();
                        final msg = (data['message'] ?? '').toString();
                        final type = (data['type'] ?? '').toString();
                        final createdAt = data['created_at'];

                        IconData icon = Icons.notifications_active_rounded;
                        if (type == 'report_new') icon = Icons.report_rounded;
                        if (type == 'takedown')
                          icon = Icons.delete_forever_rounded;
                        if (type == 'approval')
                          icon = Icons.check_circle_rounded;
                        if (type == 'rejection') icon = Icons.cancel_rounded;
                        if (type == 'report_update')
                          icon = Icons.update_rounded;

                        return Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: _border),
                          ),
                          child: ListTile(
                            leading: Icon(icon, color: Colors.red[800]),
                            title: Text(
                              title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: _textPrimary,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  msg,
                                  style: const TextStyle(
                                    color: _textMuted,
                                    height: 1.35,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _format(createdAt),
                                  style: const TextStyle(
                                    color: _textMuted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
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
