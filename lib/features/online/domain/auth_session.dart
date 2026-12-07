/// Authenticated session returned by the cloud backend.
final class AuthSession {
  const AuthSession({
    required this.userId,
    required this.username,
    required this.token,
    required this.isChildAccount,
    required this.parentalConsentGranted,
  });

  final String userId;
  final String username;
  final String token;
  final bool isChildAccount;
  final bool parentalConsentGranted;

  AuthSession copyWith({bool? parentalConsentGranted}) => AuthSession(
    userId: userId,
    username: username,
    token: token,
    isChildAccount: isChildAccount,
    parentalConsentGranted:
        parentalConsentGranted ?? this.parentalConsentGranted,
  );

  @override
  bool operator ==(Object other) =>
      other is AuthSession &&
      other.userId == userId &&
      other.username == username &&
      other.token == token &&
      other.isChildAccount == isChildAccount &&
      other.parentalConsentGranted == parentalConsentGranted;

  @override
  int get hashCode => Object.hash(
    userId,
    username,
    token,
    isChildAccount,
    parentalConsentGranted,
  );
}
