import 'package:campus_chronicles/model/news_model.dart';
import 'package:campus_chronicles/repository/cloudinary_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class NewsRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final CloudinaryRepository cloudinary;

  NewsRepository({CloudinaryRepository? cloudinary})
      : cloudinary = cloudinary ??
            CloudinaryRepository(
              cloudName: 'campus-chronicles',
              uploadPreset: 'campus-chronicles',
            );

  CollectionReference get _newsCol => _firestore.collection('news');
  CollectionReference get _archiveCol => _firestore.collection('archive_news');
  CollectionReference get _categoriesCol => _firestore.collection('categories');

  Future<void> addNews(NewsModel news) async {
    // ✅ status + created_at are included by news.toMap()
    await _newsCol.add(news.toMap(useServerTimestamp: true));
  }

  // Optional: if you ever want repository-based filtering
  Stream<List<NewsModel>> watchNews(
      {int? categoryId, String status = 'approved'}) {
    Query query = _newsCol
        .where('status', isEqualTo: status)
        .orderBy('created_at', descending: true);

    if (categoryId != null) {
      query = query.where('category_id', isEqualTo: categoryId);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>;
        data['id'] = doc.id;
        return NewsModel.fromMap(data);
      }).toList();
    });
  }

  // Future<void> archiveNews(String docId) async {
  //   final docRef = _newsCol.doc(docId);
  //   final doc = await docRef.get();
  //   if (!doc.exists) throw Exception('News not found');

  //   final data = doc.data() as Map<String, dynamic>;
  //   await _archiveCol.doc(docRef.id).set(data);
  //   await docRef.delete();
  // }
  Future<void> archiveNews(String docId) async {
    final docRef = _newsCol.doc(docId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('News not found');

    final data = doc.data() as Map<String, dynamic>;

    await _archiveCol.doc(docId).set({
      ...data,
      'archived_at': FieldValue.serverTimestamp(),
      'original_news_id': docId,
    });

    await docRef.delete();
  }

  final CollectionReference _userArchiveCol =
      FirebaseFirestore.instance.collection('user_archive_news');

  Future<void> userArchiveNews(String docId) async {
    final docRef = _newsCol.doc(docId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('News not found');

    final data = doc.data() as Map<String, dynamic>;

    await _userArchiveCol.add({
      ...data,
      'archived_at': FieldValue.serverTimestamp(),
      'original_news_id': docId,
    });

    await docRef.delete();
  }

  Future<void> restoreNews(String docId) async {
    final docRef = _archiveCol.doc(docId);
    final doc = await docRef.get();
    if (!doc.exists) throw Exception('Archived news not found');

    final data = doc.data() as Map<String, dynamic>;
    await _newsCol.doc(docRef.id).set(data);
    await docRef.delete();
  }

  Future<void> deleteNewsFromArchive(String docId) async {
    await _archiveCol.doc(docId).delete();
  }

  Future<List<Map<String, dynamic>>> fetchCategories() async {
    final snapshot = await _categoriesCol.get();
    return snapshot.docs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      return <String, dynamic>{
        'id': data['id'] ?? doc.id,
        'name': data['name'] ?? '',
      };
    }).toList();
  }

  // ✅ KEEP THIS (fixes your EditNewsView errors)
  Future<void> updateNewsById(
    String newsId, {
    String? title,
    String? subtitle,
    String? content,
    String? newImageFilePath,
    int? categoryId,
  }) async {
    final Map<String, dynamic> updateData = {};

    if (title != null) updateData['title'] = title;
    if (subtitle != null) updateData['subtitle'] = subtitle;
    if (content != null) updateData['content'] = content;
    if (newImageFilePath != null) updateData['img_url'] = newImageFilePath;

    if (categoryId != null) {
      updateData['category_id'] = categoryId;

      final catSnapshot = await _categoriesCol
          .where('id', isEqualTo: categoryId)
          .limit(1)
          .get();

      if (catSnapshot.docs.isNotEmpty) {
        final catData = catSnapshot.docs.first.data() as Map<String, dynamic>;
        updateData['category_name'] = catData['name'] ?? '';
      }
    }

    if (updateData.isEmpty) return;
    await _newsCol.doc(newsId).update(updateData);
  }

  Future<void> deleteNewsDoc(String newsId) async {
    await _firestore.collection('news').doc(newsId).delete();
  }
}
