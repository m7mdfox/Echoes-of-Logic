import 'package:drift/native.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_offline_sync_repository.dart';
import 'package:echoes_of_logic/features/online/application/auth_controller.dart';
import 'package:echoes_of_logic/features/online/domain/auth_session.dart';
import 'package:echoes_of_logic/features/online/domain/cloud_save_record.dart';
import 'package:echoes_of_logic/features/online/domain/community_post.dart';
import 'package:echoes_of_logic/features/online/domain/online_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeOnlineRepository implements OnlineRepository {
  _FakeOnlineRepository({this.failSubmit = false});

  bool failSubmit;
  final List<CommunityPost> submitted = <CommunityPost>[];

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    bool isChildAccount = false,
    String? parentEmail,
    bool parentalConsentGranted = false,
  }) async => throw UnimplementedError();

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async => throw UnimplementedError();

  @override
  Future<void> updateParentalConsent({
    required String token,
    required bool granted,
  }) async {}

  @override
  Future<void> uploadCloudSave({
    required String token,
    required SaveEnvelope envelope,
  }) async {}

  @override
  Future<CloudSaveRecord> fetchCloudSave({
    required String token,
    required String slotId,
    bool fallbackPrevious = false,
  }) async => throw UnimplementedError();

  @override
  Future<List<CommunityPost>> fetchCommunityPosts({String? regionId}) async =>
      <CommunityPost>[];

  @override
  Future<CommunityPost> submitCommunityPost({
    required String token,
    required String regionId,
    required String title,
    required String body,
  }) async {
    if (failSubmit) {
      throw const NetworkFailure('offline');
    }
    final post = CommunityPost(
      id: 'p1',
      authorUsername: 'alice',
      regionId: regionId,
      title: title,
      body: body,
      createdAtUtc: DateTime.utc(2026, 12, 7),
      moderationStatus: 'approved',
    );
    submitted.add(post);
    return post;
  }
}

void main() {
  late SaveDatabase database;
  late DriftOfflineSyncRepository syncRepository;

  setUp(() {
    database = SaveDatabase(NativeDatabase.memory());
    syncRepository = DriftOfflineSyncRepository(database);
    addTearDown(database.close);
  });

  ProviderContainer createContainer({
    required _FakeOnlineRepository onlineRepository,
    AuthSession? session,
    bool failSubmit = false,
  }) {
    return ProviderContainer(
      overrides: [
        onlineRepositoryProvider.overrideWithValue(onlineRepository),
        offlineSyncRepositoryProvider.overrideWithValue(syncRepository),
        authControllerProvider.overrideWith(
          () => AuthController(initialSession: session),
        ),
      ],
    );
  }

  const session = AuthSession(
    userId: 'u1',
    username: 'alice',
    token: 'tok',
    isChildAccount: false,
    parentalConsentGranted: true,
  );

  test('PEGI-7 local rejection', () async {
    final online = _FakeOnlineRepository();
    final container = createContainer(
      onlineRepository: online,
      session: session,
    );
    addTearDown(container.dispose);

    await container
        .read(communityHubControllerProvider.notifier)
        .submitPost(
          regionId: 'pathmere_village_1',
          title: 'tip',
          body: 'this is shit',
        );

    final state = container.read(communityHubControllerProvider);
    expect(state.lastRejectionMessage, isA<String>());
    expect(online.submitted, isEmpty);
  });

  test('online publish', () async {
    final online = _FakeOnlineRepository();
    final container = createContainer(
      onlineRepository: online,
      session: session,
    );
    addTearDown(container.dispose);

    await container
        .read(communityHubControllerProvider.notifier)
        .submitPost(
          regionId: 'pathmere_village_1',
          title: 'tip',
          body: 'clean body',
        );

    final state = container.read(communityHubControllerProvider);
    expect(state.posts, hasLength(1));
    expect(online.submitted, hasLength(1));
  });

  test('offline draft queuing and flush', () async {
    final online = _FakeOnlineRepository(failSubmit: true);
    final container = createContainer(
      onlineRepository: online,
      session: session,
    );
    addTearDown(container.dispose);

    await container
        .read(communityHubControllerProvider.notifier)
        .submitPost(
          regionId: 'pathmere_village_1',
          title: 'tip',
          body: 'clean body',
        );

    expect(await syncRepository.pendingCount(), 1);

    online.failSubmit = false;
    await container.read(cloudSyncControllerProvider.notifier).flushQueue();
    expect(await syncRepository.pendingCount(), 0);
  });
}
