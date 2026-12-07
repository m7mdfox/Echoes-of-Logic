import 'dart:io';

import 'package:echoes_backend/src/auth/jwt_service.dart';
import 'package:echoes_backend/src/config/server_config.dart';
import 'package:echoes_backend/src/moderation/moderation_worker.dart';
import 'package:echoes_backend/src/router.dart';
import 'package:echoes_backend/src/storage/backend_stores.dart';
import 'package:echoes_backend/src/storage/postgres_backend_stores.dart';
import 'package:echoes_backend/src/storage/s3_save_archive_store.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;

Future<void> main() async {
  final config = ServerConfig.fromEnvironment();

  AuthStore authStore = InMemoryAuthStore();
  CommunityStore communityStore = InMemoryCommunityStore();
  ModerationQueueStore queue = InMemoryModerationQueueStore();
  SaveArchiveStore saveStore = InMemorySaveArchiveStore();

  PostgresBackendStores? postgres;
  if (config.databaseUrl != null && config.databaseUrl!.isNotEmpty) {
    postgres = await PostgresBackendStores.open(config.databaseUrl!);
    authStore = postgres;
    communityStore = postgres;
    queue = postgres;
  }

  if (config.s3Bucket != null && config.s3Bucket!.isNotEmpty) {
    final accessKeyId = Platform.environment['AWS_ACCESS_KEY_ID'] ?? '';
    final secretAccessKey = Platform.environment['AWS_SECRET_ACCESS_KEY'] ?? '';
    if (accessKeyId.isNotEmpty && secretAccessKey.isNotEmpty) {
      saveStore = S3SaveArchiveStore(
        bucket: config.s3Bucket!,
        region: config.awsRegion,
        endpoint: config.s3Endpoint,
        accessKeyId: accessKeyId,
        secretAccessKey: secretAccessKey,
        sessionToken: Platform.environment['AWS_SESSION_TOKEN'],
      );
    }
  }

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
    await postgres?.close();
    await server.close(force: true);
    exit(0);
  });
}
