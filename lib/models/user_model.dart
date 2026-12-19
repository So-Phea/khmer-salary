class AppUser {
  final String id;
  final String name;
  final String email;
  final String role;
  final bool isPremium;
  final bool isAuthenticated;

  const AppUser({
    this.id = 'user_1',
    this.name = 'Khmer Salary',
    this.email = '',
    this.role = '',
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
      name: json['name']?.toString() ?? 'Khmer Salary',
      email: json['email']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      isPremium: json['isPremium'] as bool? ?? true,
      isAuthenticated: json['isAuthenticated'] as bool? ?? true,
    );
  }
}
