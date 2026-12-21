class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.roles,
    required this.permissions,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    final roles = (json['roles'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map((role) => UserRole.fromJson(role))
        .toList();

    return AuthUser(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['fullName'] as String,
      roles: roles,
      permissions: (json['permissions'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toSet(),
    );
  }

  final String id;
  final String email;
  final String fullName;
  final List<UserRole> roles;
  final Set<String> permissions;

  bool get canManageUsers => permissions.contains('user:manage');
}

class RegistrationDetails {
  const RegistrationDetails({
    required this.accountType,
    required this.fullName,
    required this.phone,
    required this.email,
    required this.password,
    this.companyName,
    this.taxId,
    this.registrationCountry,
  });

  final String accountType;
  final String fullName;
  final String phone;
  final String email;
  final String password;
  final String? companyName;
  final String? taxId;
  final String? registrationCountry;

  Map<String, Object?> toJson() => {
    'accountType': accountType,
    'fullName': fullName,
    'phone': phone,
    'email': email,
    'password': password,
    if (companyName != null) 'companyName': companyName,
    if (taxId != null) 'taxId': taxId,
    if (registrationCountry != null) 'registrationCountry': registrationCountry,
  };
}

class UserRole {
  const UserRole({required this.code, required this.name});

  factory UserRole.fromJson(Map<String, dynamic> json) =>
      UserRole(code: json['code'] as String, name: json['name'] as String);

  final String code;
  final String name;
}

class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.email,
    required this.fullName,
    required this.isActive,
    required this.roles,
    this.accountType = 'INDIVIDUAL',
    this.companyName = '',
    this.taxId = '',
    this.registrationCountry = 'RB',
    this.phone = '',
  });

  factory ManagedUser.fromJson(Map<String, dynamic> json) => ManagedUser(
    id: json['id'] as String,
    email: json['email'] as String,
    fullName: json['fullName'] as String,
    isActive: json['isActive'] as bool,
    accountType: json['accountType'] as String? ?? 'INDIVIDUAL',
    companyName: json['companyName'] as String? ?? '',
    taxId: json['taxId'] as String? ?? '',
    registrationCountry: json['registrationCountry'] as String? ?? 'RB',
    phone: json['phone'] as String? ?? '',
    roles: (json['roles'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(UserRole.fromJson)
        .toList(),
  );

  final String id;
  final String email;
  final String fullName;
  final bool isActive;
  final String accountType;
  final String companyName;
  final String taxId;
  final String registrationCountry;
  final String phone;
  final List<UserRole> roles;
}

class AuthException implements Exception {
  const AuthException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
