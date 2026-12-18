class User {
  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.phone,
  });

  final int id;
  final String name;
  final String email;
  final String role;
  final String? phone;

  factory User.fromJson(Map<String, dynamic> json) => User(
        id: int.parse(json['id'].toString()),
        name: json['name'] as String,
        email: json['email'] as String,
        role: json['role'] as String,
        phone: json['phone'] as String?,
      );
}

class ManagedUser extends User {
  const ManagedUser({
    required super.id,
    required super.name,
    required super.email,
    required super.role,
    required this.isActive,
    super.phone,
  });

  final bool isActive;

  factory ManagedUser.fromJson(Map<String, dynamic> json) => ManagedUser(
        id: int.parse(json['id'].toString()),
        name: json['name'] as String,
        email: json['email'] as String,
        role: json['role'] as String,
        phone: json['phone'] as String?,
        isActive: json['is_active'] == true || json['is_active'] == 1,
      );
}
