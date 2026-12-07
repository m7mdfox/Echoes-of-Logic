import 'dart:convert';

import 'package:echoes_backend/src/auth/jwt_service.dart';
import 'package:echoes_backend/src/config/server_config.dart';
import 'package:echoes_backend/src/moderation/moderation_worker.dart';
import 'package:echoes_backend/src/router.dart';
import 'package:echoes_backend/src/storage/backend_stores.dart';
import 'package:shelf/shelf.dart';
import 'package:test/test.dart';

void main() {
  late BackendRouter backend;
  late InMemoryAuthStore authStore;
  late InMemoryCommunityStore communityStore;
  late InMemoryModerationQueueStore queue;
  late ModerationWorker worker;
  late JwtService jwt;
  late String token;

  setUp(() async {
    authStore = InMemoryAuthStore();
    communityStore = InMemoryCommunityStore();
    queue = InMemoryModerationQueueStore();
    jwt = JwtService('test-secret');
    worker = ModerationWorker(
      queue: queue,
      pollInterval: const Duration(milliseconds: 10),
    );
    backend = BackendRouter(
      config: const ServerConfig(
        port: 8080,
        role: 'all',
        jwtSecret: 'test-secret',
        moderationPollMs: 10,
      ),
      authStore: authStore,
      saveStore: InMemorySaveArchiveStore(),
      communityStore: communityStore,
      queue: queue,
      jwt: jwt,
      worker: worker,
    );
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

  test('PEGI-7 blocks profanity under 500ms', () async {
    final sw = Stopwatch()..start();
    final res = await send(
      'POST',
      '/api/v1/community/posts',
      body: {'title': 'tip', 'body': 'this is shit advice'},
    );
    sw.stop();
    expect(res.statusCode, 422);
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(json['error'], 'content_rejected');
    expect(sw.elapsedMilliseconds, lessThan(500));
  });

  test('PEGI-7 blocks email, phone, url, address', () async {
    for (final text in <String>[
      'email me at a@b.com',
      'call 123-456-7890',
      'visit https://example.com',
      '123 Main Street',
    ]) {
      final res = await send(
        'POST',
        '/api/v1/community/posts',
        body: {'title': 't', 'body': text},
      );
      expect(res.statusCode, 422, reason: text);
    }
  });

  test('clean strategy post publishes and enqueues audit', () async {
    final res = await send(
      'POST',
      '/api/v1/community/posts',
      body: {
        'title': 'Strategy tip',
        'body': 'Use loops to solve the puzzle',
        'regionId': 'pathmere_village_1',
      },
    );
    expect(res.statusCode, 201);
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    expect(json['status'], 'approved');

    final listRes = await send(
      'GET',
      '/api/v1/community/posts',
      q: 'regionId=pathmere_village_1',
    );
    final listJson =
        jsonDecode(await listRes.readAsString()) as Map<String, dynamic>;
    final posts = listJson['posts'] as List;
    expect(posts, isNotEmpty);

    // async worker drains queue
    final processed = await worker.processOnce();
    expect(processed, greaterThanOrEqualTo(1));
    expect(queue.length, 0);
  });

  test('filter by region', () async {
    await send(
      'POST',
      '/api/v1/community/posts',
      body: {'title': 'r1', 'body': 'body1', 'regionId': 'region_a'},
    );
    await send(
      'POST',
      '/api/v1/community/posts',
      body: {'title': 'r2', 'body': 'body2', 'regionId': 'region_b'},
    );

    final res = await send(
      'GET',
      '/api/v1/community/posts',
      q: 'regionId=region_a',
    );
    final json = jsonDecode(await res.readAsString()) as Map<String, dynamic>;
    final posts = json['posts'] as List;
    expect(posts.length, 1);
    expect((posts.first as Map)['regionId'], 'region_a');
  });
}
