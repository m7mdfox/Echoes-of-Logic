import 'dart:io';

import 'package:echoes_backend/src/auth/jwt_service.dart';
import 'package:echoes_backend/src/config/server_config.dart';
import 'package:echoes_backend/src/moderation/moderation_worker.dart';
import 'package:echoes_backend/src/router.dart';
import 'package:echoes_backend/src/storage/backend_stores.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final config = ServerConfig.fromEnvironment();

  final authStore = InMemoryAuthStore();
  final saveStore = InMemorySaveArchiveStore();
  final communityStore = InMemoryCommunityStore();
  final queue = InMemoryModerationQueueStore();
  final jwt = JwtService(config.jwtSecret);

  ModerationWorker? worker;
  if (config.runsWorker) {
    worker = ModerationWorker(
      queue: queue,
      pollInterval: Duration(milliseconds: config.moderationPollMs),
    );
    worker.start();
  }

  final backend = BackendRouter(
    config: config,
    authStore: authStore,
    saveStore: saveStore,
    communityStore: communityStore,
    queue: queue,
    jwt: jwt,
    worker: worker,
  );

  final handler = backend.handler;
  final server = await shelf_io.serve(
    handler,
    InternetAddress.anyIPv4,
    config.port,
  );
  // ignore: avoid_print
  print(
    'Echoes backend listening on ${server.address.host}:${server.port} '
    '(role=${config.role})',
  );

  ProcessSignal.sigint.watch().listen((_) async {
    worker?.stop();
    await server.close(force: true);
    exit(0);
  });
}
