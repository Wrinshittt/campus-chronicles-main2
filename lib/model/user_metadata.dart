// lib/model/user_metadata.dart
class UserMetadata {
  final String userId;
  final String firstName;
  final String lastName;
  final String role; // 👈 added
  final String? avatarUrl;
  final DateTime createdAt;

  UserMetadata({
    required this.userId,
    required this.firstName,
    required this.lastName,
    this.role = 'user', // 👈 default
    this.avatarUrl,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'first_name': firstName,
      'last_name': lastName,
      'role': role, // 👈 save role in Firestore
      'avatar_url': avatarUrl,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory UserMetadata.fromMap(Map<String, dynamic> map) {
    return UserMetadata(
      userId: map['user_id'] as String,
      firstName: map['first_name'] as String? ?? '',
      lastName: map['last_name'] as String? ?? '',
      role: map['role'] as String? ?? 'user', // 👈 default if missing
      avatarUrl: map['avatar_url'] as String?,
      createdAt: DateTime.tryParse(map['created_at'] ?? '') ?? DateTime.now(),
    );
  }
}
