import 'package:drift/native.dart';
import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/constants/app_routes.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/data/database/save_database.dart';
import 'package:echoes_of_logic/data/repositories/drift_offline_sync_repository.dart';
import 'package:echoes_of_logic/features/online/application/auth_controller.dart';
import 'package:echoes_of_logic/features/online/domain/auth_session.dart';
import 'package:echoes_of_logic/features/online/domain/cloud_save_record.dart';
import 'package:echoes_of_logic/features/online/domain/community_post.dart';
import 'package:echoes_of_logic/features/online/domain/online_repository.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_repository.dart';
import 'package:echoes_of_logic/ui/screens/home_screen.dart';
import 'package:echoes_of_logic/ui/screens/online_hub_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class FakeOnlineRepository implements OnlineRepository {
  AuthSession? session;
  final List<CommunityPost> posts = <CommunityPost>[];
  bool shouldFailSubmit = false;
  CloudSaveRecord? cloudRecord;

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    bool isChildAccount = false,
    String? parentEmail,
    bool parentalConsentGranted = false,
  }) async {
    session = AuthSession(
      userId: 'user-1',
      username: username,
      token: 'token-1',
      isChildAccount: isChildAccount,
      parentalConsentGranted: parentalConsentGranted,
    );
    return session!;
  }

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    session ??= AuthSession(
      userId: 'user-1',
      username: username,
      token: 'token-1',
      isChildAccount: false,
      parentalConsentGranted: true,
    );
    return session!;
  }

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
  }) async {
    return cloudRecord!;
  }

  @override
  Future<List<CommunityPost>> fetchCommunityPosts({String? regionId}) async {
    if (regionId == null) return List<CommunityPost>.from(posts);
    return posts.where((post) => post.regionId == regionId).toList();
  }

  @override
  Future<CommunityPost> submitCommunityPost({
    required String token,
    required String regionId,
    required String title,
    required String body,
  }) async {
    if (shouldFailSubmit) throw Exception('offline');
    final post = CommunityPost(
      id: 'post-1',
      authorUsername: session?.username ?? 'anonymous',
      regionId: regionId,
      title: title,
      body: body,
      createdAtUtc: DateTime.utc(2026, 12, 7),
      moderationStatus: 'approved',
    );
    posts.insert(0, post);
    return post;
  }
}

({Widget widget, ProviderContainer container, GoRouter router}) harness({
  required FakeOnlineRepository online,
  AuthSession? session,
  SaveDatabase? syncDatabase,
  DriftOfflineSyncRepository? syncRepository,
}) {
  final database = syncDatabase ?? SaveDatabase(NativeDatabase.memory());
  final repository = syncRepository ?? DriftOfflineSyncRepository(database);
  final router = GoRouter(
    initialLocation: AppRoutes.home,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.home,
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: AppRoutes.online,
        builder: (context, state) => const OnlineHubScreen(),
      ),
    ],
  );
  addTearDown(router.dispose);
  final container = ProviderContainer(
    overrides: [
      onlineRepositoryProvider.overrideWithValue(online),
      saveRepositoryProvider.overrideWithValue(_FakeSaveRepository()),
      offlineSyncRepositoryProvider.overrideWithValue(repository),
      if (session != null)
        authControllerProvider.overrideWith(
          () => AuthController(initialSession: session),
        ),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(database.close);
  return (
    widget: UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ),
    container: container,
    router: router,
  );
}

class _FakeSaveRepository implements SaveRepository {
  final Map<String, GameSaveSnapshot> slots = <String, GameSaveSnapshot>{};

  @override
  Future<void> save(GameSaveSnapshot snapshot) async {
    slots[snapshot.slotId] = snapshot;
  }

  @override
  Future<GameSaveSnapshot?> load(String slotId) async => slots[slotId];

  @override
  Future<bool> hasSave(String slotId) async => slots.containsKey(slotId);

  @override
  Future<void> delete(String slotId) async => slots.remove(slotId);
}

void main() {
  testWidgets('opens and returns from OnlineHubScreen', (tester) async {
    final online = FakeOnlineRepository();
    final setup = harness(online: online);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-online-hub-button')));
    await tester.pumpAndSettle();

    expect(find.byType(OnlineHubScreen), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('NEW GAME'), findsOneWidget);
  });

  testWidgets('registers a child account and grants consent', (tester) async {
    final online = FakeOnlineRepository();
    final setup = harness(online: online);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-online-hub-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Create Account').first);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Username'),
      'childuser',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Password'),
      'secret',
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Parent Email'),
      'parent@example.com',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Create Account'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Signed in as childuser'), findsOneWidget);
    expect(find.text('Grant Parental Consent'), findsOneWidget);

    await tester.tap(find.text('Grant Parental Consent'));
    await tester.pumpAndSettle();

    expect(find.text('PEGI-7 parental consent: Granted'), findsOneWidget);
  });

  testWidgets('syncs and restores cloud backup', (tester) async {
    final online = FakeOnlineRepository();
    final snapshot = GameSaveSnapshot(
      schemaVersion: 4,
      slotId: 'primary',
      regionId: 'pathmere_village_1',
      playerX: 12,
      playerY: 4,
      updatedAtUtc: DateTime.utc(2026, 12, 7),
    );
    final envelope = SaveEnvelopeCodec.encode(
      snapshot,
      key: SaveEnvelopeCodec.defaultEncryptionKey,
    );
    online.cloudRecord = CloudSaveRecord(
      slotId: 'primary',
      regionId: snapshot.regionId,
      schemaVersion: snapshot.schemaVersion,
      updatedAtUtc: snapshot.updatedAtUtc.toIso8601String(),
      encryptedPayload: envelope.encryptedPayload,
      checksumSha256: envelope.checksumSha256,
      isFallbackBackup: false,
    );

    final syncDatabase = SaveDatabase(NativeDatabase.memory());
    final syncRepository = DriftOfflineSyncRepository(syncDatabase);
    await syncRepository.enqueueSaveSync(envelope);

    final session = AuthSession(
      userId: 'user-1',
      username: 'tester',
      token: 'token-1',
      isChildAccount: false,
      parentalConsentGranted: true,
    );
    final setup = harness(
      online: online,
      session: session,
      syncDatabase: syncDatabase,
      syncRepository: syncRepository,
    );

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-online-hub-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('CLOUD SYNC'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('online-sync-now-button')));
    await tester.pumpAndSettle();

    expect(find.textContaining('0 item(s) remaining'), findsOneWidget);

    await tester.tap(find.byKey(const Key('online-restore-cloud-button')));
    await tester.pumpAndSettle();

    expect(find.text('Restored latest cloud backup.'), findsOneWidget);
  });

  testWidgets('blocks unsafe community tip and publishes clean tip', (
    tester,
  ) async {
    final online = FakeOnlineRepository();
    final session = AuthSession(
      userId: 'user-1',
      username: 'tester',
      token: 'token-1',
      isChildAccount: false,
      parentalConsentGranted: true,
    );
    final setup = harness(online: online, session: session);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-online-hub-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.text('COMMUNITY'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Unsafe tip',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Body'),
      'Email me at person@example.com',
    );
    await tester.tap(find.text('Post Tip'));
    await tester.pumpAndSettle();

    expect(find.textContaining('PEGI 7'), findsWidgets);

    await tester.enterText(
      find.widgetWithText(TextField, 'Title'),
      'Clean tip',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Body'),
      'Use the blue switch twice.',
    );
    await tester.tap(find.text('Post Tip'));
    await tester.pumpAndSettle();

    expect(find.text('Clean tip'), findsOneWidget);
  });

  testWidgets('updates backend base URL at runtime', (tester) async {
    final online = FakeOnlineRepository();
    final setup = harness(online: online);

    await tester.pumpWidget(setup.widget);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-online-hub-button')));
    await tester.pumpAndSettle();

    expect(
      setup.container.read(backendBaseUrlProvider),
      'https://16-171-136-128.sslip.io',
    );
    expect(find.text('Server Endpoint'), findsOneWidget);

    await tester.tap(find.text('Server Endpoint'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('ADB Localhost'));
    await tester.pumpAndSettle();

    expect(
      setup.container.read(backendBaseUrlProvider),
      'http://localhost:8080',
    );

    await tester.enterText(
      find.byKey(const Key('online-server-url-field')),
      'http://192.168.1.5:8080',
    );
    await tester.tap(find.byKey(const Key('online-server-url-apply-button')));
    await tester.pumpAndSettle();

    expect(
      setup.container.read(backendBaseUrlProvider),
      'http://192.168.1.5:8080',
    );
  });
}
