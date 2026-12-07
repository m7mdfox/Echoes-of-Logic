import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/auth_context.dart';
import '../auth/jwt_service.dart';
import '../moderation/pegi7_moderation_filter.dart';
import '../storage/backend_stores.dart';

class CommunityHandler {
  CommunityHandler({
    required this.store,
    required this.authStore,
    required this.jwt,
    required this.queue,
    this.filter = const Pegi7ModerationFilter(),
  });

  final CommunityStore store;
  final AuthStore authStore;
  final JwtService jwt;
  final ModerationQueueStore queue;
  final Pegi7ModerationFilter filter;

  Router get router {
    final r = Router();
    r.get('/posts', _list);
    r.post('/posts', _create);
    return r;
  }

  Future<Response> _list(Request request) async {
    final regionId = request.url.queryParameters['regionId'];
    final posts = await store.listApproved(regionId: regionId);
    return Response.ok(
      jsonEncode({'posts': posts.map((p) => p.toJson()).toList()}),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _create(Request request) async {
    final gate = await parentalConsentGate(request, jwt, authStore);
    if (gate != null) return gate;

    final userId = authenticatedUserId(request, jwt)!;
    final user = await authStore.findById(userId);
    if (user == null) {
      return Response(
        401,
        body: jsonEncode({'error': 'unauthorized'}),
        headers: {'content-type': 'application/json'},
      );
    }

    final body = await _readJson(request);
    if (body == null) {
      return _badRequest('invalid json');
    }
    final title = body['title']?.toString().trim();
    final postBody = body['body']?.toString().trim();
    final regionId = body['regionId']?.toString();

    if (title == null ||
        title.isEmpty ||
        postBody == null ||
        postBody.isEmpty) {
      return _badRequest('title and body required');
    }

    final combined = '$title\n$postBody';
    final result = filter.check(combined);
    if (!result.allowed) {
      return Response(
        422,
        body: jsonEncode({
          'error': 'content_rejected',
          'message': result.reason ?? 'Content not allowed for PEGI 7.',
        }),
        headers: {'content-type': 'application/json'},
      );
    }

    final post = CommunityPost(
      id: newId(),
      authorId: userId,
      authorUsername: user.username,
      title: title,
      body: postBody,
      regionId: regionId,
      status: 'approved',
    );
    await store.addPost(post);
    await queue.enqueue(post.id);

    return Response(
      201,
      body: jsonEncode(post.toJson()),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Map<String, dynamic>?> _readJson(Request request) async {
    try {
      final text = await request.readAsString();
      if (text.trim().isEmpty) return null;
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  Response _badRequest(String msg) => Response(
    400,
    body: jsonEncode({'error': msg}),
    headers: {'content-type': 'application/json'},
  );
}
