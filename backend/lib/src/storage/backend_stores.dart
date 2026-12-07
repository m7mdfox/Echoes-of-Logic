import 'dart:convert';
import 'dart:math';

/// User record persisted by [AuthStore].
class UserRecord {
  UserRecord({
    required this.id,
    required this.username,
    required this.passwordHash,
    required this.salt,
    this.isChildAccount = false,
    this.parentEmail,
    this.parentalConsentGranted = false,
  });

  final String id;
  final String username;
  final String passwordHash;
  final String salt;
  final bool isChildAccount;
  final String? parentEmail;
  bool parentalConsentGranted;
}

abstract class AuthStore {
  Future<UserRecord?> findByUsername(String username);
  Future<UserRecord?> findById(String id);
  Future<void> save(UserRecord user);
}

class InMemoryAuthStore implements AuthStore {
  final Map<String, UserRecord> _byUsername = <String, UserRecord>{};
  final Map<String, UserRecord> _byId = <String, UserRecord>{};

  @override
  Future<UserRecord?> findByUsername(String username) async =>
      _byUsername[username.toLowerCase()];

  @override
  Future<UserRecord?> findById(String id) async => _byId[id];

  @override
  Future<void> save(UserRecord user) async {
    _byUsername[user.username.toLowerCase()] = user;
    _byId[user.id] = user;
  }
}

/// Verified cloud save record.
class CloudSaveRecord {
  CloudSaveRecord({
    required this.encryptedPayload,
    required this.checksumSha256,
    required this.schemaVersion,
    required this.regionId,
    required this.updatedAtUtc,
    DateTime? storedAt,
  }) : storedAt = storedAt ?? DateTime.now().toUtc();

  final String encryptedPayload;
  final String checksumSha256;
  final int schemaVersion;
  final String regionId;
  final String updatedAtUtc;
  final DateTime storedAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'encryptedPayload': encryptedPayload,
    'checksumSha256': checksumSha256,
    'schemaVersion': schemaVersion,
    'regionId': regionId,
    'updatedAtUtc': updatedAtUtc,
    'storedAt': storedAt.toIso8601String(),
  };
}

abstract class SaveArchiveStore {
  Future<void> put(String userId, String slotId, CloudSaveRecord record);
  Future<CloudSaveRecord?> getLatest(String userId, String slotId);
  Future<CloudSaveRecord?> getPrevious(String userId, String slotId);
}

class InMemorySaveArchiveStore implements SaveArchiveStore {
  final Map<String, List<CloudSaveRecord>> _records =
      <String, List<CloudSaveRecord>>{};

  String _key(String userId, String slotId) => '$userId::$slotId';

  @override
  Future<void> put(String userId, String slotId, CloudSaveRecord record) async {
    final key = _key(userId, slotId);
    final list = _records.putIfAbsent(key, () => <CloudSaveRecord>[]);
    list.insert(0, record);
    if (list.length > 2) {
      list.removeRange(2, list.length);
    }
  }

  @override
  Future<CloudSaveRecord?> getLatest(String userId, String slotId) async {
    final list = _records[_key(userId, slotId)];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  @override
  Future<CloudSaveRecord?> getPrevious(String userId, String slotId) async {
    final list = _records[_key(userId, slotId)];
    if (list == null || list.length < 2) return null;
    return list[1];
  }
}

/// Community post record.
class CommunityPost {
  CommunityPost({
    required this.id,
    required this.authorId,
    required this.authorUsername,
    required this.title,
    required this.body,
    this.regionId,
    this.status = 'approved',
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now().toUtc();

  final String id;
  final String authorId;
  final String authorUsername;
  final String title;
  final String body;
  final String? regionId;
  final String status;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'authorId': authorId,
    'authorUsername': authorUsername,
    'title': title,
    'body': body,
    'regionId': regionId,
    'status': status,
    'createdAt': createdAt.toIso8601String(),
  };
}

abstract class CommunityStore {
  Future<void> addPost(CommunityPost post);
  Future<List<CommunityPost>> listApproved({String? regionId});
}

class InMemoryCommunityStore implements CommunityStore {
  final List<CommunityPost> _posts = <CommunityPost>[];

  @override
  Future<void> addPost(CommunityPost post) async {
    _posts.add(post);
  }

  @override
  Future<List<CommunityPost>> listApproved({String? regionId}) async {
    return _posts
        .where((p) => p.status == 'approved')
        .where((p) => regionId == null || p.regionId == regionId)
        .toList(growable: false);
  }
}

abstract class ModerationQueueStore {
  Future<void> enqueue(String postId);
  Future<String?> dequeue();
  int get length;
  List<String> get pending;
}

class InMemoryModerationQueueStore implements ModerationQueueStore {
  final List<String> _queue = <String>[];

  @override
  Future<void> enqueue(String postId) async {
    _queue.add(postId);
  }

  @override
  Future<String?> dequeue() async {
    if (_queue.isEmpty) return null;
    return _queue.removeAt(0);
  }

  @override
  int get length => _queue.length;

  @override
  List<String> get pending => List<String>.unmodifiable(_queue);
}

/// Generates a random id.
String newId() {
  final r = Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// Generates a random salt.
String newSalt() {
  final r = Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}
