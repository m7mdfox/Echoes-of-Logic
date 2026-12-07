import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'auth/auth_handler.dart';
import 'auth/jwt_service.dart';
import 'community/community_handler.dart';
import 'config/server_config.dart';
import 'moderation/moderation_worker.dart';
import 'saves/cloud_save_handler.dart';
import 'storage/backend_stores.dart';

class BackendRouter {
  BackendRouter({
    required this.config,
    required this.authStore,
    required this.saveStore,
    required this.communityStore,
    required this.queue,
    required this.jwt,
    this.worker,
  });

  final ServerConfig config;
  final AuthStore authStore;
  final SaveArchiveStore saveStore;
  final CommunityStore communityStore;
  final ModerationQueueStore queue;
  final JwtService jwt;
  final ModerationWorker? worker;

  Handler get handler {
    final router = Router();

    router.get('/api/v1/health', (Request request) {
      return Response.ok(
        jsonEncode({'status': 'ok', 'role': config.role}),
        headers: {'content-type': 'application/json'},
      );
    });

    if (config.runsApi) {
      final auth = AuthHandler(store: authStore, jwt: jwt);
      final saves = CloudSaveHandler(
        store: saveStore,
        authStore: authStore,
        jwt: jwt,
      );
      final community = CommunityHandler(
        store: communityStore,
        authStore: authStore,
        jwt: jwt,
        queue: queue,
      );

      router.mount('/api/v1/auth/', auth.router.call);
      router.mount('/api/v1/saves/', saves.router.call);
      router.mount('/api/v1/community/', community.router.call);
    }

    final pipeline = const Pipeline()
        .addMiddleware(_jsonErrorMiddleware())
        .addMiddleware(_corsMiddleware())
        .addHandler(router.call);

    return pipeline;
  }

  Middleware _jsonErrorMiddleware() {
    return (Handler inner) {
      return (Request request) async {
        try {
          return await inner(request);
        } catch (e) {
          return Response.internalServerError(
            body: jsonEncode({
              'error': 'internal_error',
              'message': e.toString(),
            }),
            headers: {'content-type': 'application/json'},
          );
        }
      };
    };
  }

  Middleware _corsMiddleware() {
    return (Handler inner) {
      return (Request request) async {
        if (request.method == 'OPTIONS') {
          return Response.ok(
            '',
            headers: {
              'access-control-allow-origin': '*',
              'access-control-allow-methods': 'GET, POST, PUT, DELETE, OPTIONS',
              'access-control-allow-headers': 'Content-Type, Authorization',
            },
          );
        }
        final response = await inner(request);
        return response.change(headers: {'access-control-allow-origin': '*'});
      };
    };
  }
}
