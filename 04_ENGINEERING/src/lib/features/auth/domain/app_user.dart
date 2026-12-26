class AppUser {
  final String id;
  final String phone;
  final String name;
  final String role;
  final DateTime createdAt;

  const AppUser({
    required this.id,
    required this.phone,
    required this.name,
    required this.role,
    required this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id']?.toString() ?? '',
        phone: json['phone']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        role: json['role']?.toString() ?? 'customer',
        createdAt: DateTime.tryParse(json['created_at']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'phone': phone,
        'name': name,
        'role': role,
        'created_at': createdAt.toIso8601String(),
      };
}
