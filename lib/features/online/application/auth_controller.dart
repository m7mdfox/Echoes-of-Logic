import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../domain/auth_session.dart';
import '../domain/online_repository.dart';

final class AuthController extends Notifier<AuthSession?> {
  AuthController({this.initialSession});

  final AuthSession? initialSession;

  @override
  AuthSession? build() => initialSession;

  OnlineRepository get _repository => ref.read(onlineRepositoryProvider);

  Future<void> register({
    required String username,
    required String password,
    bool isChildAccount = false,
    String? parentEmail,
    bool parentalConsentGranted = false,
  }) async {
    final session = await _repository.register(
      username: username,
      password: password,
      isChildAccount: isChildAccount,
      parentEmail: parentEmail,
      parentalConsentGranted: parentalConsentGranted,
    );
    state = session;
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    state = await _repository.login(username: username, password: password);
  }

  Future<void> grantParentalConsent(bool granted) async {
    final current = state;
    if (current == null) {
      throw StateError('No authenticated session.');
    }
    await _repository.updateParentalConsent(
      token: current.token,
      granted: granted,
    );
    state = current.copyWith(parentalConsentGranted: granted);
  }

  void logout() => state = null;
}
