/// The `data` object of the sign-in response, saved in the same shape to
/// restore the session.
class SessionUserModel {
  const SessionUserModel({
    required this.userId,
    required this.email,
    required this.name,
    required this.role,
    this.lastLogin,
  });

  final String userId;
  final String email;
  final String name;

  /// The backend role as received (e.g. `SupervisorForAd`).
  final String role;
  final DateTime? lastLogin;

  factory SessionUserModel.fromJson(Map<String, dynamic> json) {
    return SessionUserModel(
      userId: '${json['userId'] ?? ''}',
      email: '${json['email'] ?? ''}'.trim(),
      name: '${json['name'] ?? ''}'.trim(),
      role: '${json['role'] ?? ''}',
      lastLogin: DateTime.tryParse('${json['lastLogin'] ?? ''}'),
    );
  }

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'email': email,
        'name': name,
        'role': role,
        'lastLogin': lastLogin?.toIso8601String(),
      };
}
