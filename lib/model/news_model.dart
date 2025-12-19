import 'package:cloud_firestore/cloud_firestore.dart';

class NewsModel {
  final String? id;
  final String userId;

  final String authorName;
  final String? authorAvatar;

  final String title;
  final String subtitle;
  final String content;

  final int categoryId;
  final String categoryName;

  final String? imgUrl;

  final DateTime? createdAt;

  final String status; // pending | approved | rejected
  final String? approvedBy;
  final DateTime? approvedAt;

  final String? rejectedBy;
  final DateTime? rejectedAt;

  const NewsModel({
    required this.id,
    required this.userId,
    required this.authorName,
    required this.authorAvatar,
    required this.title,
    required this.subtitle,
    required this.content,
    required this.categoryId,
    required this.categoryName,
    required this.imgUrl,
    required this.createdAt,
    required this.status,
    required this.approvedBy,
    required this.approvedAt,
    this.rejectedBy,
    this.rejectedAt,
  });

  Map<String, dynamic> toMap({bool useServerTimestamp = true}) {
    return {
      'user_id': userId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'title': title,
      'subtitle': subtitle,
      'content': content,
      'category_id': categoryId,
      'category_name': categoryName,
      'img_url': imgUrl,

      // ✅ critical
      'status': status,

      // ✅ critical for ordering/index
      'created_at': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : (createdAt ?? DateTime.now()),

      'approved_by': approvedBy,
      'approved_at': approvedAt == null
          ? null
          : (useServerTimestamp ? FieldValue.serverTimestamp() : approvedAt),

      'rejected_by': rejectedBy,
      'rejected_at': rejectedAt == null
          ? null
          : (useServerTimestamp ? FieldValue.serverTimestamp() : rejectedAt),
    };
  }

  factory NewsModel.fromMap(Map<String, dynamic> map) {
    DateTime? parseDT(dynamic raw) {
      if (raw == null) return null;
      if (raw is Timestamp) return raw.toDate();
      if (raw is DateTime) return raw;
      if (raw is String) return DateTime.tryParse(raw);
      return null;
    }

    return NewsModel(
      id: map['id']?.toString(),
      userId: (map['user_id'] ?? '').toString(),
      authorName: (map['author_name'] ?? '').toString(),
      authorAvatar: map['author_avatar']?.toString(),
      title: (map['title'] ?? '').toString(),
      subtitle: (map['subtitle'] ?? '').toString(),
      content: (map['content'] ?? '').toString(),
      categoryId: (map['category_id'] is int)
          ? map['category_id']
          : int.tryParse(map['category_id'].toString()) ?? 0,
      categoryName: (map['category_name'] ?? '').toString(),
      imgUrl: map['img_url']?.toString(),
      createdAt: parseDT(map['created_at']),
      status: (map['status'] ?? 'pending').toString(),
      approvedBy: map['approved_by']?.toString(),
      approvedAt: parseDT(map['approved_at']),
      rejectedBy: map['rejected_by']?.toString(),
      rejectedAt: parseDT(map['rejected_at']),
    );
  }
}
