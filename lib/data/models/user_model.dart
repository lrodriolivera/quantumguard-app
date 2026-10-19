class QgUser {
  QgUser({
    required this.id,
    required this.email,
    this.firstName = '',
    this.lastName = '',
    this.isActive = true,
    this.createdAt,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final bool isActive;
  final DateTime? createdAt;

  String get displayName {
    final name = '$firstName $lastName'.trim();
    return name.isEmpty ? email : name;
  }

  factory QgUser.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String? v) =>
        (v == null || v.isEmpty) ? null : DateTime.tryParse(v);
    return QgUser(
      id: json['id'] as String? ?? '',
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      isActive: json['is_active'] as bool? ?? true,
      createdAt: parseDate(json['created_at'] as String?),
    );
  }
}
