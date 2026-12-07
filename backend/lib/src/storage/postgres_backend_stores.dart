import 'package:postgres/postgres.dart';

import 'backend_stores.dart';

/// PostgreSQL-backed stores for auth, community posts and moderation queue.
class PostgresBackendStores
    implements AuthStore, CommunityStore, ModerationQueueStore {
  PostgresBackendStores._(this._connection, this._queued);

  final Connection _connection;
  final List<String> _queued;

  static Future<PostgresBackendStores> open(String databaseUrl) async {
    final connection = await Connection.openFromUrl(databaseUrl);
    final queued = <String>[];
    final stores = PostgresBackendStores._(connection, queued);
    await stores.ensureSchema();
    await stores._loadQueue();
    return stores;
  }

  Future<void> ensureSchema() async {
    await _connection.execute('''
CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  is_child_account BOOLEAN NOT NULL DEFAULT FALSE,
  parent_email TEXT,
  parental_consent_granted BOOLEAN NOT NULL DEFAULT FALSE
)
''');

    await _connection.execute('''
CREATE TABLE IF NOT EXISTS save_metadata (
  user_id TEXT NOT NULL,
  slot_id TEXT NOT NULL,
  latest_key TEXT,
  previous_key TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (user_id, slot_id)
)
''');

    await _connection.execute('''
CREATE TABLE IF NOT EXISTS community_posts (
  id TEXT PRIMARY KEY,
  author_id TEXT NOT NULL,
  author_username TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  region_id TEXT,
  status TEXT NOT NULL DEFAULT 'approved',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
)
''');

    await _connection.execute('''
CREATE TABLE IF NOT EXISTS moderation_queue (
  post_id TEXT PRIMARY KEY
)
''');
  }

  Future<void> _loadQueue() async {
    final result = await _connection.execute(
      'SELECT post_id FROM moderation_queue ORDER BY post_id',
    );
    _queued
      ..clear()
      ..addAll(result.map((row) => row[0] as String));
  }

  Future<void> close() => _connection.close();

  @override
  Future<UserRecord?> findByUsername(String username) async {
    final result = await _connection.execute(
      Sql.named(
        'SELECT id, username, password_hash, salt, is_child_account, '
        'parent_email, parental_consent_granted FROM users '
        'WHERE LOWER(username) = LOWER(@username)',
      ),
      parameters: {'username': username},
    );
    if (result.isEmpty) return null;
    final row = result.first;
    return UserRecord(
      id: row[0] as String,
      username: row[1] as String,
      passwordHash: row[2] as String,
      salt: row[3] as String,
      isChildAccount: row[4] as bool,
      parentEmail: row[5] as String?,
      parentalConsentGranted: row[6] as bool,
    );
  }

  @override
  Future<UserRecord?> findById(String id) async {
    final result = await _connection.execute(
      Sql.named(
        'SELECT id, username, password_hash, salt, is_child_account, '
        'parent_email, parental_consent_granted FROM users WHERE id = @id',
      ),
      parameters: {'id': id},
    );
    if (result.isEmpty) return null;
    final row = result.first;
    return UserRecord(
      id: row[0] as String,
      username: row[1] as String,
      passwordHash: row[2] as String,
      salt: row[3] as String,
      isChildAccount: row[4] as bool,
      parentEmail: row[5] as String?,
      parentalConsentGranted: row[6] as bool,
    );
  }

  @override
  Future<void> save(UserRecord user) async {
    await _connection.execute(
      Sql.named('''
INSERT INTO users (
  id, username, password_hash, salt, is_child_account, parent_email,
  parental_consent_granted
) VALUES (
  @id, @username, @passwordHash, @salt, @isChildAccount, @parentEmail,
  @parentalConsentGranted
)
ON CONFLICT (id) DO UPDATE SET
  username = EXCLUDED.username,
  password_hash = EXCLUDED.password_hash,
  salt = EXCLUDED.salt,
  is_child_account = EXCLUDED.is_child_account,
  parent_email = EXCLUDED.parent_email,
  parental_consent_granted = EXCLUDED.parental_consent_granted
'''),
      parameters: <String, Object?>{
        'id': user.id,
        'username': user.username,
        'passwordHash': user.passwordHash,
        'salt': user.salt,
        'isChildAccount': user.isChildAccount,
        'parentEmail': user.parentEmail,
        'parentalConsentGranted': user.parentalConsentGranted,
      },
    );
  }

  @override
  Future<void> addPost(CommunityPost post) async {
    await _connection.execute(
      Sql.named('''
INSERT INTO community_posts (
  id, author_id, author_username, title, body, region_id, status, created_at
) VALUES (
  @id, @authorId, @authorUsername, @title, @body, @regionId, @status, @createdAt
)
'''),
      parameters: <String, Object?>{
        'id': post.id,
        'authorId': post.authorId,
        'authorUsername': post.authorUsername,
        'title': post.title,
        'body': post.body,
        'regionId': post.regionId,
        'status': post.status,
        'createdAt': post.createdAt,
      },
    );
  }

  @override
  Future<List<CommunityPost>> listApproved({String? regionId}) async {
    final result = regionId == null
        ? await _connection.execute(
            'SELECT id, author_id, author_username, title, body, region_id, '
            'status, created_at FROM community_posts WHERE status = \'approved\'',
          )
        : await _connection.execute(
            Sql.named(
              'SELECT id, author_id, author_username, title, body, region_id, '
              'status, created_at FROM community_posts '
              'WHERE status = \'approved\' AND region_id = @regionId',
            ),
            parameters: {'regionId': regionId},
          );

    return result
        .map(
          (row) => CommunityPost(
            id: row[0] as String,
            authorId: row[1] as String,
            authorUsername: row[2] as String,
            title: row[3] as String,
            body: row[4] as String,
            regionId: row[5] as String?,
            status: row[6] as String,
            createdAt: row[7] as DateTime,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> enqueue(String postId) async {
    await _connection.execute(
      Sql.named(
        'INSERT INTO moderation_queue (post_id) VALUES (@postId) '
        'ON CONFLICT (post_id) DO NOTHING',
      ),
      parameters: {'postId': postId},
    );
    if (!_queued.contains(postId)) _queued.add(postId);
  }

  @override
  Future<String?> dequeue() async {
    final result = await _connection.execute(
      'DELETE FROM moderation_queue WHERE post_id = '
      '(SELECT post_id FROM moderation_queue ORDER BY post_id LIMIT 1) '
      'RETURNING post_id',
    );
    if (result.isEmpty) return null;
    final id = result.first[0] as String;
    _queued.remove(id);
    return id;
  }

  @override
  int get length => _queued.length;

  @override
  List<String> get pending => List<String>.unmodifiable(_queued);
}
