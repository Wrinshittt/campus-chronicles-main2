import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ✅ Import your drawer file (CODE 2)
import 'package:campus_chronicles/views/admin/admin_app_drawer.dart';

class ApprovalPage extends StatefulWidget {
  const ApprovalPage({super.key});

  @override
  State<ApprovalPage> createState() => _ApprovalPageState();
}

class _ApprovalPageState extends State<ApprovalPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final ScrollController _scrollController = ScrollController();

  String selectedStatus = 'pending';

  final List<Map<String, String>> _tabs = const [
    {'label': 'Pending', 'value': 'pending'},
    {'label': 'Approved', 'value': 'approved'},
    {'label': 'Rejected', 'value': 'rejected'},
  ];

  // Demo list is still here for UI preview; actions will update Firestore if docId exists.
  final List<Map<String, String>> _demoItems = [
    {
      'docId': 'demo_1', // replace with real Firestore doc id
      'title': 'Intramurals Schedule Updated',
      'author': 'Student Council',
      'body':
          'New schedule posted for upcoming games. Please check the updated times and venues. Teams must confirm participation by Friday.',
      'status': 'pending',
      'imageUrl':
          'https://images.unsplash.com/photo-1521412644187-c49fa049e84d?auto=format&fit=crop&w=1400&q=60',
    },
    {
      'docId': 'demo_2',
      'title': 'Library Hours Extended',
      'author': 'Admin Office',
      'body':
          'The library will stay open until 10pm starting next week. Please bring your ID when entering after 7pm.',
      'status': 'approved',
      'imageUrl':
          'https://images.unsplash.com/photo-1524995997946-a1c2e315a42f?auto=format&fit=crop&w=1400&q=60',
    },
    {
      'docId': 'demo_3',
      'title': 'Unverified Incident Report',
      'author': 'Anonymous',
      'body':
          'This post contains claims that need verification before publishing. Please attach sources and provide a clear timeline.',
      'status': 'rejected',
      'imageUrl':
          'https://images.unsplash.com/photo-1520975916090-3105956dac38?auto=format&fit=crop&w=1400&q=60',
    },
  ];

  // ---------- Firestore config ----------
  static const String newsCollection = 'news';
  static const String fieldApprovalStatus = 'approval_status';
  static const String fieldReviewedAt = 'reviewed_at';
  static const String fieldRejectionReason = 'rejection_reason';

  // Rejection reasons shown in the modal dropdown
  final List<String> _rejectionReasons = const [
    'Incomplete details / missing information',
    'Misleading or unverified content',
    'Inappropriate language or imagery',
    'Spam / promotional content',
    'Duplicate post',
    'Violates campus guidelines',
    'Other',
  ];

  // Track loading per item (so buttons disable while updating)
  final Set<String> _busyIds = <String>{};

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ---------- Helpers (UI) ----------
  Color _statusColor(String status) {
    switch (status) {
      case 'approved':
        return const Color(0xFF1B7F4B);
      case 'rejected':
        return const Color(0xFFB42318);
      default:
        return const Color(0xFFB54708);
    }
  }

  IconData _statusIcon(String status) {
    switch (status) {
      case 'approved':
        return Icons.verified_rounded;
      case 'rejected':
        return Icons.block_rounded;
      default:
        return Icons.schedule_rounded;
    }
  }

  String _prettyStatus(String status) {
    switch (status) {
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Rejected';
      default:
        return 'Pending';
    }
  }

  // ---------- Actions ----------
  Future<void> _updateApprovalStatus({
    required String docId,
    required String newStatus,
    String? rejectionReason,
  }) async {
    setState(() => _busyIds.add(docId));

    try {
      await _firestore.collection(newsCollection).doc(docId).update({
        fieldApprovalStatus: newStatus,
        fieldReviewedAt: FieldValue.serverTimestamp(),
        if (newStatus == 'rejected')
          fieldRejectionReason: rejectionReason ?? '',
      });

      // Update local demo list so UI changes immediately in this sample screen
      final idx = _demoItems.indexWhere((e) => e['docId'] == docId);
      if (idx != -1) {
        _demoItems[idx] = {
          ..._demoItems[idx],
          'status': newStatus,
        };
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated to ${newStatus.toUpperCase()}')),
      );

      setState(() {}); // refresh visible list
    } catch (e) {
      debugPrint('Error updating approval status: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Failed to update status. Check Firestore docId/fields.')),
      );
    } finally {
      if (mounted) setState(() => _busyIds.remove(docId));
    }
  }

  Future<bool> _confirmApprove() async {
    final res = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Approve this post?'),
        content:
            const Text('This will publish the post and mark it as approved.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Future<String?> _showRejectReasonModal() async {
    String? selected = _rejectionReasons.first;
    final TextEditingController otherCtrl = TextEditingController();

    final result = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isOther = selected == 'Other';

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 6,
                bottom: MediaQuery.of(context).viewInsets.bottom + 16,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Reject Post',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Select a reason for rejection:',
                    style: TextStyle(
                      color: Color(0xFF6B7280),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selected,
                    items: _rejectionReasons
                        .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                        .toList(),
                    onChanged: (v) => setModalState(() => selected = v),
                    decoration: InputDecoration(
                      labelText: 'Reason',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  if (isOther) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: otherCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Specify reason',
                        hintText: 'Write the reason...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        final reason = (selected == 'Other')
                            ? otherCtrl.text.trim()
                            : (selected ?? '').trim();

                        if (reason.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content:
                                    Text('Please provide a rejection reason.')),
                          );
                          return;
                        }

                        Navigator.pop(context, reason);
                      },
                      icon: const Icon(Icons.block_rounded),
                      label: const Text('Confirm Rejection'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFB42318),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
              ),
            );
          },
        );
      },
    );

    otherCtrl.dispose();
    return result;
  }

  // ---------- UI ----------
  Widget _buildTopTabs() {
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
            _scrollController.jumpTo(
              _scrollController.offset - (details.primaryDelta ?? 0),
            );
          },
          child: SingleChildScrollView(
            controller: _scrollController,
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            child: Row(
              children: _tabs.map((tab) {
                final value = tab['value']!;
                final label = tab['label']!;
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
                                  : value == 'approved'
                                      ? Icons.verified_rounded
                                      : Icons.block_rounded,
                              size: 16,
                              color: selected
                                  ? Colors.white
                                  : const Color(0xFF111827),
                            ),
                            const SizedBox(width: 8),
                            Text(label),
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
              loadingBuilder: (context, loadingChild, loadingProgress) {
                if (loadingProgress == null) return loadingChild;
                return Container(
                  color: const Color(0xFFEDEEF3),
                  child: const Center(child: CircularProgressIndicator()),
                );
              },
              errorBuilder: (context, error, stackTrace) {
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
                  colors: [
                    Color(0x55000000),
                    Color(0x00000000),
                  ],
                ),
              ),
            ),
          ],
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), size: 14, color: c),
          const SizedBox(width: 6),
          Text(
            _prettyStatus(status),
            style: TextStyle(
              color: c,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 0.2,
            ),
          ),
        ],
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

  Widget _buildPostCard({
    required String docId,
    required String title,
    required String author,
    required String body,
    required String status,
    required String imageUrl,
  }) {
    final isPending = status == 'pending';
    final isBusy = _busyIds.contains(docId);

    final approveBg = const Color(0xFF1B7F4B);
    final rejectBg = const Color(0xFFB42318);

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
            _postImage(imageUrl),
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
                _statusBadge(status),
              ],
            ),
            const SizedBox(height: 10),
            _metaRow(icon: Icons.person_outline_rounded, text: author),
            const SizedBox(height: 12),
            Text(
              body,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF374151),
                fontSize: 13.5,
                height: 1.35,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (isPending) ...[
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () async {
                              final ok = await _confirmApprove();
                              if (!ok) return;
                              await _updateApprovalStatus(
                                docId: docId,
                                newStatus: 'approved',
                              );
                            },
                      icon: isBusy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded),
                      label: const Text('Approve'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: approveBg,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        elevation: 0,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () async {
                              final reason = await _showRejectReasonModal();
                              if (reason == null) return; // cancelled
                              await _updateApprovalStatus(
                                docId: docId,
                                newStatus: 'rejected',
                                rejectionReason: reason,
                              );
                            },
                      icon: const Icon(Icons.close_rounded),
                      label: const Text('Reject'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: rejectBg,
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
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.inbox_rounded, size: 48, color: Color(0xFF9CA3AF)),
            SizedBox(height: 12),
            Text(
              'No items here yet',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Color(0xFF111827),
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Try switching tabs to view different statuses.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF6B7280),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visibleItems =
        _demoItems.where((e) => e['status'] == selectedStatus).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF6F7FB),
      appBar: AppBar(
        title: const Text('Approvals'),
        centerTitle: true,
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        elevation: 0,
      ),

      // ✅ DISPLAY ADMIN DRAWER (CODE 2)
      drawer: const AdminAppDrawer(),

      body: Column(
        children: [
          _buildTopTabs(),
          Expanded(
            child: visibleItems.isEmpty
                ? _emptyState()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: visibleItems.length,
                    itemBuilder: (context, i) {
                      final item = visibleItems[i];
                      return _buildPostCard(
                        docId: item['docId']!,
                        title: item['title']!,
                        author: item['author']!,
                        body: item['body']!,
                        status: item['status']!,
                        imageUrl: item['imageUrl']!,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
