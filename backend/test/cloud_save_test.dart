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
  late String token;

  setUp(() async {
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
    // register a user
    final regReq = Request(
      'POST',
      Uri.parse('http://localhost/api/v1/auth/register'),
      body: jsonEncode({'username': 'u', 'password': 'p'}),
      headers: {'content-type': 'application/json'},
    );
    final regRes = await backend.handler(regReq);
    final json =
        jsonDecode(await regRes.readAsString()) as Map<String, dynamic>;
    token = json['token'] as String;
  });

  Future<Response> send(
    String method,
    String path, {
    Object? body,
    String? q,
  }) async {
    final uri = Uri.parse('http://localhost$path${q == null ? '' : '?$q'}');
    final request = Request(
      method,
      uri,
      body: body == null ? null : jsonEncode(body),
      headers: {
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
    );
    return backend.handler(request);
  }

  String sha(String input) => sha256.convert(utf8.encode(input)).toString();

  test('upload with valid checksum succeeds', () async {
    final payload = 'encrypted-blob-1';
    final res = await send(
      'PUT',
      '/api/v1/saves/slot1',
      body: {
        'encryptedPayload': payload,
        'checksumSha256': sha(payload),
        'schemaVersion': 2,
        'regionId': 'pathmere_village_1',
        'updatedAtUtc': '2026-01-01T00:00:00Z',
      },
    );
    expect(res.statusCode, 200);
  });

  test('upload with corrupted checksum returns 422', () async {
    final payload = 'encrypted-blob-2';
    final res = await send(
      'PUT',
      '/api/v1/saves/slot1',
      body: {
        'encryptedPayload': payload,
        'checksumSha256': 'deadbeef',
        'schemaVersion': 2,
        'regionId': 'pathmere_village_1',
        'updatedAtUtc': '2026-01-01T00:00:00Z',
      },
    );
    expect(res.statusCode, 422);
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(json['error'], 'checksum_mismatch');
  });

  test('latest + previous backup retention and fallback', () async {
    final p1 = 'payload-v1';
    await send(
      'PUT',
      '/api/v1/saves/slot1',
      body: {
        'encryptedPayload': p1,
        'checksumSha256': sha(p1),
        'schemaVersion': 2,
        'regionId': 'pathmere_village_1',
        'updatedAtUtc': '2026-01-01T00:00:00Z',
      },
    );
    final p2 = 'payload-v2';
    await send(
      'PUT',
      '/api/v1/saves/slot1',
      body: {
        'encryptedPayload': p2,
        'checksumSha256': sha(p2),
        'schemaVersion': 2,
        'regionId': 'pathmere_village_1',
        'updatedAtUtc': '2026-01-02T00:00:00Z',
      },
    );

    final latestRes = await send('GET', '/api/v1/saves/slot1');
    expect(latestRes.statusCode, 200);
    final latest =
        jsonDecode(await latestRes.readAsString()) as Map<String, dynamic>;
    expect(latest['encryptedPayload'], p2);

    final prevRes = await send(
      'GET',
      '/api/v1/saves/slot1',
      q: 'fallback=previous',
    );
    expect(prevRes.statusCode, 200);
    final prev =
        jsonDecode(await prevRes.readAsString()) as Map<String, dynamic>;
    expect(prev['encryptedPayload'], p1);
  });

  test('get missing save returns 404', () async {
    final res = await send('GET', '/api/v1/saves/nope');
    expect(res.statusCode, 404);
  });
}
