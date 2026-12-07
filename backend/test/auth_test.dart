import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:echoes_backend/src/auth/jwt_service.dart';
import 'package:echoes_backend/src/config/server_config.dart';
import 'package:echoes_backend/src/router.dart';
import 'package:echoes_backend/src/storage/backend_stores.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  late BackendRouter backend;
  late InMemoryAuthStore authStore;
  late JwtService jwt;

  setUp(() {
    authStore = InMemoryAuthStore();
    jwt = JwtService('test-secret');
    backend = BackendRouter(
      config: const ServerConfig(
        port: 8080,
        role: 'all',
        jwtSecret: 'test-secret',
        moderationPollMs: 10,
      ),
      authStore: authStore,
      saveStore: InMemorySaveArchiveStore(),
      communityStore: InMemoryCommunityStore(),
      queue: InMemoryModerationQueueStore(),
      jwt: jwt,
    );
  });

  Future<Response> send(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final request = Request(
      method,
      Uri.parse('http://localhost$path'),
      body: body == null ? null : jsonEncode(body),
      headers: {
        'content-type': 'application/json',
        if (token != null) 'authorization': 'Bearer $token',
      },
    );
    return backend.handler(request);
  }

  test('register issues JWT and stores user', () async {
    final res = await send(
      'POST',
      '/api/v1/auth/register',
      body: {
        'username': 'alice',
        'password': 'secret123',
        'isChildAccount': false,
      },
    );
    expect(res.statusCode, 201);
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(json['token'], isA<String>());
    expect(json['username'], 'alice');
    expect(json['isChildAccount'], false);
    expect(jwt.verify(json['token'] as String), isNotNull);
  });

  test('register duplicate username returns 409', () async {
    await send(
      'POST',
      '/api/v1/auth/register',
      body: {'username': 'alice', 'password': 'secret123'},
    );
    final res = await send(
      'POST',
      '/api/v1/auth/register',
      body: {'username': 'alice', 'password': 'other'},
    );
    expect(res.statusCode, 409);
  });

  test('login succeeds with correct credentials', () async {
    await send(
      'POST',
      '/api/v1/auth/register',
      body: {'username': 'bob', 'password': 'pw'},
    );
    final res = await send(
      'POST',
      '/api/v1/auth/login',
      body: {'username': 'bob', 'password': 'pw'},
    );
    expect(res.statusCode, 200);
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(json['token'], isA<String>());
  });

  test('login fails with wrong password', () async {
    await send(
      'POST',
      '/api/v1/auth/register',
      body: {'username': 'bob', 'password': 'pw'},
    );
    final res = await send(
      'POST',
      '/api/v1/auth/login',
      body: {'username': 'bob', 'password': 'wrong'},
    );
    expect(res.statusCode, 401);
  });

  test(
    'child account parental consent gate returns 403 without consent',
    () async {
      final reg = await send(
        'POST',
        '/api/v1/auth/register',
        body: {
          'username': 'kid',
          'password': 'pw',
          'isChildAccount': true,
          'parentalConsentGranted': false,
        },
      );
      final token =
          (jsonDecode(await reg.readAsString())
                  as Map<String, dynamic>)['token']
              as String;

      final saveRes = await send(
        'PUT',
        '/api/v1/saves/slot1',
        token: token,
        body: {
          'encryptedPayload': 'abc',
          'checksumSha256': _sha256('abc'),
          'schemaVersion': 2,
          'regionId': 'pathmere_village_1',
          'updatedAtUtc': '2026-01-01T00:00:00Z',
        },
      );
      expect(saveRes.statusCode, 403);
      final json =
          jsonDecode(await saveRes.readAsString()) as Map<String, dynamic>;
      expect(json['error'], 'parental_consent_required');
    },
  );

  test('parental consent update grants access', () async {
    final reg = await send(
      'POST',
      '/api/v1/auth/register',
      body: {
        'username': 'kid2',
        'password': 'pw',
        'isChildAccount': true,
        'parentalConsentGranted': false,
      },
    );
    final token =
        (jsonDecode(await reg.readAsString()) as Map<String, dynamic>)['token']
            as String;

    final consentRes = await send(
      'POST',
      '/api/v1/auth/parental-consent',
      token: token,
      body: {'granted': true},
    );
    expect(consentRes.statusCode, 200);
    final cj =
        jsonDecode(await consentRes.readAsString()) as Map<String, dynamic>;
    expect(cj['parentalConsentGranted'], true);

    final saveRes = await send(
      'PUT',
      '/api/v1/saves/slot1',
      token: token,
      body: {
        'encryptedPayload': 'abc',
        'checksumSha256': _sha256('abc'),
        'schemaVersion': 2,
        'regionId': 'pathmere_village_1',
        'updatedAtUtc': '2026-01-01T00:00:00Z',
      },
    );
    expect(saveRes.statusCode, 200);
  });

  test('invalid JWT rejected', () async {
    final res = await send(
      'GET',
      '/api/v1/saves/slot1',
      token: 'bad.token.here',
    );
    expect(res.statusCode, 401);
  });
}

String _sha256(String input) {
  return sha256.convert(utf8.encode(input)).toString();
}
