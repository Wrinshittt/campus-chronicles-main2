class RegisterUserModel {
  final String? id;
  final String firstName;
  final String lastName;
  final String email;
  final String role; // 👈 new
  final String? userId;
  final DateTime? createdAt;

  RegisterUserModel({
    this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    this.role = 'user',
    this.userId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory RegisterUserModel.fromMap(Map<String, dynamic> map) {
    return RegisterUserModel(
      id: map['id'],
      firstName: map['first_name'],
      lastName: map['last_name'],
      email: map['email'],
      role: map['role'] ?? 'user',
      userId: map['user_id'],
      createdAt:
          map['created_at'] != null ? DateTime.parse(map['created_at']) : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'role': role,
      'user_id': userId,
      'created_at':
          createdAt?.toIso8601String() ?? DateTime.now().toIso8601String(),
    };
  }
}
