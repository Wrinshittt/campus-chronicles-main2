import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:campus_chronicles/views/admin/admin_app_drawer.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final ScrollController _chipScroll = ScrollController();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String selectedStatus = 'pending';

  @override
  void dispose() {
    _chipScroll.dispose();
    super.dispose();
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'allowed':
        return const Color(0xFF1B7F4B);
      case 'takedown':
        return const Color(0xFFB42318);
      case 'pending':
      default:
        return const Color(0xFFB54708);
    }
  }

  String _prettyStatus(String status) {
    switch (status) {
      case 'allowed':
        return 'Allowed';
      case 'takedown':
        return 'Taken Down';
      case 'pending':
      default:
        return 'Pending';
    }
  }

  Widget _buildFilterBar() {
    final filters = <Map<String, String>>[
      {'label': 'Pending', 'value': 'pending'},
      {'label': 'Allowed', 'value': 'allowed'},
      {'label': 'Taken Down', 'value': 'takedown'},
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Container(
        height: 46,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE7E7EF)),
          boxShadow: const [
            BoxShadow(
              blurRadius: 10,
              offset: Offset(0, 4),
              color: Color(0x0F000000),
            ),
          ],
        ),
        child: GestureDetector(
          onHorizontalDragUpdate: (details) {
            _chipScroll
                .jumpTo(_chipScroll.offset - (details.primaryDelta ?? 0));
          },
          child: SingleChildScrollView(
            controller: _chipScroll,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: filters.map((f) {
                final value = f['value']!;
                final selected = selectedStatus == value;

                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => selectedStatus = value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: selected ? Colors.black : Colors.transparent,
                      ),
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 180),
                        style: TextStyle(
                          color:
                              selected ? Colors.white : const Color(0xFF111827),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              value == 'pending'
                                  ? Icons.schedule_rounded
                                  : value == 'allowed'
                                      ? Icons.verified_rounded
                                      : Icons.block_rounded,
                              size: 16,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF111827),
                            ),
                            const SizedBox(width: 8),
                            Text(f['label']!),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final c = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: c.withOpacity(0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.withOpacity(0.25)),
      ),
      child: Text(
        _prettyStatus(status),
        style: TextStyle(
          color: c,
          fontWeight: FontWeight.w800,
          fontSize: 12,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _metaRow({required IconData icon, required String text}) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF6B7280)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: Color(0xFF6B7280),
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _postImage(String imageUrl) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              imageUrl,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, progress) {
                if (progress == null) return child;
                return Container(
                  color: const Color(0xFFEDEEF3),
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (context, error, stack) {
                return Container(
                  color: const Color(0xFFEDEEF3),
                  child: const Center(
                    child: Icon(Icons.image_not_supported_outlined, size: 30),
                  ),
                );
              },
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [Color(0x55000000), Color(0x00000000)],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ✅ Allow ALL reports for the same news_id
  Future<void> _allowReportGroup({
    required List<String> reportIds,
  }) async {
    final admin = _auth.currentUser;
    if (admin == null) return;

    final batch = _firestore.batch();

    for (final rid in reportIds) {
      batch.update(_firestore.collection('reports').doc(rid), {
        'status': 'allowed',
        'reviewed_at': FieldValue.serverTimestamp(),
        'reviewed_by_uid': admin.uid,
        'reviewed_by_email': admin.email ?? '',
      });
    }

    await batch.commit();
  }

  /// ✅ TAKEDOWN: update ALL related reports + delete post ONCE + notify owner ONCE
  Future<void> _takeDownReportGroup({
    required String newsId,
    required List<String> reportIds,
    required String postOwnerUid,
    required String postTitle,
    required String adminChosenReason,
  }) async {
    final admin = _auth.currentUser;
    if (admin == null) return;

    final batch = _firestore.batch();

    for (final rid in reportIds) {
      batch.update(_firestore.collection('reports').doc(rid), {
        'status': 'takedown',
        'reviewed_at': FieldValue.serverTimestamp(),
        'reviewed_by_uid': admin.uid,
        'reviewed_by_email': admin.email ?? '',
        'admin_reason': adminChosenReason, // ✅ optional, saved on each report
      });
    }

    batch.delete(_firestore.collection('news').doc(newsId));

    final notifRef = _firestore
        .collection('users')
        .doc(postOwnerUid)
        .collection('notifications')
        .doc();

    batch.set(notifRef, {
      'type': 'takedown',
      'title': 'Post removed',
      'message': 'Your post "$postTitle" was taken down by admin.',
      'reason': adminChosenReason, // ✅ user sees admin-selected reason
      'news_id': newsId,
      'report_ids': reportIds,
      'created_at': FieldValue.serverTimestamp(),
      'read': false,
    });

    await batch.commit();
  }

  String _tsToText(dynamic ts) {
    if (ts is Timestamp) return ts.toDate().toLocal().toString();
    return '—';
  }

  Widget _reportsCountPill(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.black.withOpacity(0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.people_alt_rounded,
              size: 14, color: Color(0xFF111827)),
          const SizedBox(width: 6),
          Text(
            '$count reports',
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  /// ✅ Modal: show list of user-submitted reasons (all reports), then admin picks a final takedown reason
  Future<void> _showTakeDownModal({
    required String newsId,
    required String postTitle,
    required String postOwnerUid,
    required List<String> reportIds,
    required List<Map<String, dynamic>> reportsData,
  }) async {
    // build unique list of user reasons
    final Map<String, int> reasonCounts = {};
    for (final r in reportsData) {
      final reason = (r['reason'] ?? '').toString().trim();
      if (reason.isEmpty) continue;
      reasonCounts[reason] = (reasonCounts[reason] ?? 0) + 1;
    }

    final reasonsSorted = reasonCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final predefined = <String>[
      'Spam / Misleading',
      'Harassment / Hate Speech',
      'Inappropriate Content',
      'False Information',
      'Copyright / Plagiarism',
      'Violates community rules',
      'Other (admin note)',
    ];

    String selected = predefined.first;
    final otherCtrl = TextEditingController();

    final String? chosen = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Take Down Post'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reported reasons (users)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                if (reasonsSorted.isEmpty)
                  const Text(
                    'No reasons found.',
                    style: TextStyle(color: Color(0xFF6B7280)),
                  )
                else
                  ...reasonsSorted.map((e) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE7E7EF)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              e.key,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.06),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: Colors.black.withOpacity(0.10)),
                            ),
                            child: Text(
                              'x${e.value}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                                color: Color(0xFF111827),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                const SizedBox(height: 14),
                const Divider(),
                const SizedBox(height: 10),
                Text(
                  'Admin takedown reason (required)',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: Colors.grey.shade800,
                  ),
                ),
                const SizedBox(height: 8),
                ...predefined.map((r) {
                  return RadioListTile<String>(
                    value: r,
                    groupValue: selected,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(r),
                    onChanged: (v) {
                      if (v == null) return;
                      setLocal(() => selected = v);
                    },
                  );
                }).toList(),
                if (selected == 'Other (admin note)') ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: otherCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Type admin reason...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color.fromARGB(255, 255, 255, 255)),
              onPressed: () {
                final finalReason = (selected == 'Other (admin note)')
                    ? otherCtrl.text.trim()
                    : selected;

                if (finalReason.isEmpty) return; // keep dialog open
                Navigator.pop(ctx, finalReason);
              },
              child: const Text('Confirm Take Down'),
            ),
          ],
        ),
      ),
    );

    otherCtrl.dispose();
    if (chosen == null) return;

    await _takeDownReportGroup(
      newsId: newsId,
      reportIds: reportIds,
      postOwnerUid: postOwnerUid,
      postTitle: postTitle,
      adminChosenReason: chosen,
    );
  }

  Widget _groupedReportCard({
    required String status,
    required String newsId,
    required String title,
    required String authorUid,
    required String imageUrl,
    required String reporterEmailPreview,
    required String reasonPreview,
    required dynamic latestReportedAt,
    required int uniqueReporterCount,
    required List<String> reportIds,
    required List<Map<String, dynamic>> reportsData,
  }) {
    final showActions = status == 'pending';
    final statusColor = _statusColor(status);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE7E7EF)),
        boxShadow: const [
          BoxShadow(
            blurRadius: 18,
            offset: Offset(0, 8),
            color: Color(0x12000000),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _reportsCountPill(uniqueReporterCount),
                const Spacer(),
                _statusBadge(status),
              ],
            ),
            if (imageUrl.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              _postImage(imageUrl),
            ],
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF111827),
                      height: 1.15,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(Icons.tag_rounded,
                    size: 16, color: statusColor.withOpacity(0.9)),
              ],
            ),
            const SizedBox(height: 10),
            _metaRow(
                icon: Icons.person_outline_rounded,
                text: 'Author UID: $authorUid'),
            const SizedBox(height: 6),
            _metaRow(
                icon: Icons.flag_outlined,
                text: 'Latest reporter: $reporterEmailPreview'),
            const SizedBox(height: 6),
            _metaRow(
                icon: Icons.schedule_rounded,
                text: 'Latest reported: ${_tsToText(latestReportedAt)}'),
            const SizedBox(height: 12),
            Text(
              'Reason (latest)',
              style: TextStyle(
                color: Colors.grey.shade800,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              reasonPreview,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: 13.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (showActions) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _allowReportGroup(reportIds: reportIds),
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Allow Post'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF1B7F4B),
                        side: BorderSide(
                            color: const Color(0xFF1B7F4B).withOpacity(0.35)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _showTakeDownModal(
                        newsId: newsId,
                        postTitle: title,
                        postOwnerUid: authorUid,
                        reportIds: reportIds,
                        reportsData: reportsData,
                      ),
                      icon: const Icon(Icons.remove_circle_outline),
                      label: const Text('Take Down'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFB42318),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.tag_rounded,
                    size: 16, color: statusColor.withOpacity(0.9)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Post ID: $newsId • Reports: ${reportIds.length}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stream = _firestore
        .collection('reports')
        .orderBy('reported_at', descending: true)
        .snapshots();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        title: const Text('Reports'),
        centerTitle: true,
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      drawer: const AdminAppDrawer(),
      body: Column(
        children: [
          _buildFilterBar(),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: stream,
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Failed to load reports.\n\n${snap.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final allDocs = snap.data?.docs ?? [];

                final filtered = allDocs.where((d) {
                  final data = (d.data() as Map<String, dynamic>);
                  final s = (data['status'] ?? 'pending').toString();
                  return s == selectedStatus;
                }).toList();

                if (filtered.isEmpty) {
                  return Center(
                    child: Text(
                      'No reports found.',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  );
                }

                final Map<String, List<QueryDocumentSnapshot>> grouped = {};
                for (final d in filtered) {
                  final data = (d.data() as Map<String, dynamic>);
                  final nid = (data['news_id'] ?? '').toString();
                  if (nid.isEmpty) continue;
                  grouped
                      .putIfAbsent(nid, () => [])
                      .add(d as QueryDocumentSnapshot);
                }

                final groupEntries = grouped.entries.toList();

                groupEntries.sort((a, b) {
                  Timestamp? atA;
                  Timestamp? atB;
                  final da = a.value.first.data() as Map<String, dynamic>;
                  final db = b.value.first.data() as Map<String, dynamic>;
                  if (da['reported_at'] is Timestamp)
                    atA = da['reported_at'] as Timestamp;
                  if (db['reported_at'] is Timestamp)
                    atB = db['reported_at'] as Timestamp;
                  final ta = atA?.millisecondsSinceEpoch ?? 0;
                  final tb = atB?.millisecondsSinceEpoch ?? 0;
                  return tb.compareTo(ta);
                });

                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 16),
                  itemCount: groupEntries.length,
                  itemBuilder: (context, i) {
                    final entry = groupEntries[i];
                    final newsId = entry.key;
                    final docs = entry.value;

                    final latest = docs.first.data() as Map<String, dynamic>;

                    final reporterUids = <String>{};
                    for (final d in docs) {
                      final data = d.data() as Map<String, dynamic>;
                      reporterUids.add((data['reporter_uid'] ?? '').toString());
                    }
                    reporterUids.removeWhere((e) => e.trim().isEmpty);

                    final reportIds = docs.map((d) => d.id).toList();
                    final reportsData = docs
                        .map((d) => d.data() as Map<String, dynamic>)
                        .toList();

                    return _groupedReportCard(
                      status: (latest['status'] ?? 'pending').toString(),
                      newsId: (latest['news_id'] ?? newsId).toString(),
                      title: (latest['news_title'] ?? '').toString(),
                      authorUid: (latest['news_author'] ?? '').toString(),
                      imageUrl: (latest['news_image'] ?? '').toString(),
                      reporterEmailPreview:
                          (latest['reporter_email'] ?? '').toString(),
                      reasonPreview: (latest['reason'] ?? '').toString(),
                      latestReportedAt: latest['reported_at'],
                      uniqueReporterCount: reporterUids.isEmpty
                          ? docs.length
                          : reporterUids.length,
                      reportIds: reportIds,
                      reportsData: reportsData,
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
