class AppUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final bool isPremium;
  final bool isAuthenticated;

  const AppUser({
    this.id = 'user_1',
    this.name = 'Sophea Lan',
    this.email = 'sophea@tica.app',
    this.role = 'ពលករ / បុគ្គលិក (EPS Korea)',
    this.isPremium = true,
    this.isAuthenticated = true,
  });

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    String? role,
    bool? isPremium,
    bool? isAuthenticated,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      isPremium: isPremium ?? this.isPremium,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'isPremium': isPremium,
        'isAuthenticated': isAuthenticated,
      };

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id']?.toString() ?? 'user_1',
      name: json['name']?.toString() ?? 'Sophea Lan',
      email: json['email']?.toString() ?? 'sophea@tica.app',
      role: json['role']?.toString() ?? 'ពលករ / បុគ្គលិក (EPS Korea)',
      isPremium: json['isPremium'] as bool? ?? true,
      isAuthenticated: json['isAuthenticated'] as bool? ?? true,
    );
  }
}
