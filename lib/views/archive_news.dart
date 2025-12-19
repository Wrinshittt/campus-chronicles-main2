import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class ArchiveScreen extends StatefulWidget {
  const ArchiveScreen({Key? key}) : super(key: key);

  @override
  State<ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends State<ArchiveScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final fb.FirebaseAuth _auth = fb.FirebaseAuth.instance;

  List<Map<String, dynamic>> archiveList = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    fetchArchiveNews();
  }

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

  String formatDate(dynamic timestamp) {
    try {
      final dt = _safeDate(timestamp);
      return DateFormat('MMMM d, yyyy • h:mm a').format(dt);
    } catch (_) {
      return "Unknown date";
    }
  }

  Future<void> fetchArchiveNews() async {
    setState(() => isLoading = true);

    final user = _auth.currentUser;
    if (user == null) {
      setState(() {
        archiveList = [];
        isLoading = false;
      });
      return;
    }

    debugPrint("📦 Archive fetch for uid=${user.uid}");

    try {
      // ✅ If this returns empty, test without the .where() to confirm field mismatch.
      final snapshot = await _firestore
          .collection('archive_news')
          .where('user_id', isEqualTo: user.uid)
          .orderBy('created_at', descending: true)
          .get();

      final allArchiveNews = snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        return <String, dynamic>{
          'id': doc.id,
          ...data,
        };
      }).toList();

      if (!mounted) return;
      setState(() {
        archiveList = allArchiveNews;
        isLoading = false;
      });
    } catch (error) {
      debugPrint("❌ Error fetching archived news: $error");
      if (!mounted) return;

      setState(() => isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Archive load failed: $error")),
      );
    }
  }

  Future<void> retrieveNews(Map<String, dynamic> news) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;

      final String archiveDocId = news['id'] as String;

      final Map<String, dynamic> data = Map<String, dynamic>.from(news);
      data.remove('id');

      // ✅ Ensure user_id remains correct
      data['user_id'] = user.uid;

      // ✅ Restored community posts must go back to pending (per your rules)
      data['status'] = 'pending';
      data['approved_at'] = null;
      data['approved_by'] = null;
      data['rejected_at'] = null;
      data['rejected_by'] = null;
      data['rejection_reason'] = null;

      // ✅ keep timestamps, but also track restore
      data['restored_at'] = FieldValue.serverTimestamp();

      await _firestore.collection('news').add(data);
      await _firestore.collection('archive_news').doc(archiveDocId).delete();

      if (!mounted) return;
      setState(() {
        archiveList.removeWhere((item) => item['id'] == archiveDocId);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Post retrieved successfully!")),
      );

      Navigator.pop(context, true);
    } catch (error) {
      debugPrint("❌ Error retrieving post: $error");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error retrieving post: $error")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Archived News'),
        backgroundColor: Colors.red[800],
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : archiveList.isEmpty
              ? Center(
                  child: Text(
                    "No archived news available",
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              : ListView.builder(
                  itemCount: archiveList.length,
                  itemBuilder: (context, index) {
                    final news = archiveList[index];

                    final String? imageUrl = news['img_url']?.toString();
                    final String category =
                        (news['category_name'] ?? 'Uncategorized').toString();
                    final String formattedDate = formatDate(news['created_at']);

                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (imageUrl != null && imageUrl.isNotEmpty)
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(12),
                              ),
                              child: Image.network(
                                imageUrl,
                                width: double.infinity,
                                height: 300,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    Container(
                                  height: 300,
                                  color: Colors.grey[300],
                                  child: const Icon(
                                    Icons.broken_image,
                                    size: 50,
                                  ),
                                ),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      category,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.red,
                                      ),
                                    ),
                                    Text(
                                      formattedDate,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  (news['title'] ?? "No Title").toString(),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                if ((news['subtitle'] ?? '')
                                    .toString()
                                    .trim()
                                    .isNotEmpty)
                                  Text(
                                    news['subtitle'].toString(),
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontStyle: FontStyle.italic,
                                      color: Colors.grey,
                                    ),
                                  ),
                                const SizedBox(height: 8),
                                Text(
                                  (news['content'] ?? "No Content Available")
                                      .toString(),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 14),
                                ),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: ElevatedButton(
                                    onPressed: () => retrieveNews(news),
                                    child: const Text("Retrieve"),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
