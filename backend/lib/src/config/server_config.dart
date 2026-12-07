import 'dart:io';

/// Runtime configuration for the backend process.
///
/// All values are read from environment variables so the same binary runs in
/// local development, Docker and AWS ECS without recompilation.
class ServerConfig {
  const ServerConfig({
    required this.port,
    required this.role,
    required this.jwtSecret,
    required this.moderationPollMs,
    this.databaseUrl,
    this.redisUrl,
    this.s3Bucket,
  });

  /// HTTP listen port.
  final int port;

  /// Process role: `api`, `worker`, or `all` (single-process local runs).
  final String role;

  /// HMAC secret used to sign JWTs.
  final String jwtSecret;

  /// Moderation worker poll interval in milliseconds.
  final int moderationPollMs;

  /// Optional PostgreSQL connection string (unused by in-memory stores).
  final String? databaseUrl;

  /// Optional Redis connection string (unused by in-memory stores).
  final String? redisUrl;

  /// Optional S3 bucket name for save archives (unused by in-memory stores).
  final String? s3Bucket;

  factory ServerConfig.fromEnvironment() {
    return ServerConfig(
      port: int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080,
      role: (Platform.environment['SERVER_ROLE'] ?? 'all').toLowerCase(),
      jwtSecret: Platform.environment['JWT_SECRET'] ?? 'dev-secret-change-me',
      moderationPollMs:
          int.tryParse(Platform.environment['MODERATION_POLL_MS'] ?? '') ?? 200,
      databaseUrl: Platform.environment['DATABASE_URL'],
      redisUrl: Platform.environment['REDIS_URL'],
      s3Bucket: Platform.environment['S3_BUCKET'],
    );
  }

  bool get runsApi => role == 'api' || role == 'all';
  bool get runsWorker => role == 'worker' || role == 'all';
}
