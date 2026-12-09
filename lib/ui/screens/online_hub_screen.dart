import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/providers/game_providers.dart';
import '../../core/errors/app_failure.dart';
import '../../features/online/application/community_hub_controller.dart';
import '../../features/online/domain/auth_session.dart';
import '../../features/online/domain/community_post.dart';

/// Online hub for account, cloud save sync and the PEGI-7 community hub.
///
/// The screen is reachable from [HomeScreen] but never blocks offline play.
class OnlineHubScreen extends ConsumerStatefulWidget {
  const OnlineHubScreen({super.key});

  @override
  ConsumerState<OnlineHubScreen> createState() => _OnlineHubScreenState();
}

class _OnlineHubScreenState extends ConsumerState<OnlineHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _parentEmailController = TextEditingController();
  final _postTitleController = TextEditingController();
  final _postRegionController = TextEditingController(
    text: 'pathmere_village_1',
  );
  final _postBodyController = TextEditingController();
  final _serverUrlController = TextEditingController();

  bool _createAccount = false;
  bool _serverUrlExpanded = false;
  bool _isChildAccount = false;
  bool _parentalConsentGranted = false;
  String? _authError;
  String? _cloudMessage;
  String? _communityRegionFilter;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _serverUrlController.text = ref.read(backendBaseUrlProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(communityHubControllerProvider.notifier).loadPosts());
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _parentEmailController.dispose();
    _postTitleController.dispose();
    _postRegionController.dispose();
    _postBodyController.dispose();
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _authError = 'Username and password are required.');
      return;
    }
    setState(() => _authError = null);
    try {
      final controller = ref.read(authControllerProvider.notifier);
      if (_createAccount) {
        await controller.register(
          username: username,
          password: password,
          isChildAccount: _isChildAccount,
          parentEmail: _parentEmailController.text.trim().isEmpty
              ? null
              : _parentEmailController.text.trim(),
          parentalConsentGranted: _parentalConsentGranted,
        );
      } else {
        await controller.login(username: username, password: password);
      }
    } catch (error) {
      setState(() => _authError = _messageFor(error));
    }
  }

  Future<void> _grantConsent(bool granted) async {
    try {
      await ref
          .read(authControllerProvider.notifier)
          .grantParentalConsent(granted);
    } catch (error) {
      setState(() => _authError = _messageFor(error));
    }
  }

  void _applyServerUrl(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) {
      return;
    }
    ref.read(backendBaseUrlProvider.notifier).setUrl(trimmed);
    _serverUrlController.text = trimmed;
    _serverUrlController.selection = TextSelection.fromPosition(
      TextPosition(offset: _serverUrlController.text.length),
    );
  }

  Future<void> _syncNow() async {
    setState(() => _cloudMessage = null);
    await ref.read(cloudSyncControllerProvider.notifier).flushQueue();
    final state = ref.read(cloudSyncControllerProvider);
    setState(() {
      _cloudMessage = state.lastError == null
          ? 'Sync finished. ${state.pendingCount} item(s) remaining.'
          : 'Sync failed: ${state.lastError}';
    });
  }

  Future<void> _restoreCloud() async {
    setState(() => _cloudMessage = null);
    try {
      final usedFallback = await ref
          .read(cloudSyncControllerProvider.notifier)
          .restoreFromCloud();
      setState(() {
        _cloudMessage = usedFallback
            ? 'Restored previous verified backup.'
            : 'Restored latest cloud backup.';
      });
    } catch (error) {
      setState(() => _cloudMessage = 'Restore failed: ${_messageFor(error)}');
    }
  }

  Future<void> _submitPost() async {
    final title = _postTitleController.text.trim();
    final body = _postBodyController.text.trim();
    final regionId = _postRegionController.text.trim();
    if (title.isEmpty || body.isEmpty || regionId.isEmpty) {
      setState(() => _cloudMessage = null);
      return;
    }
    await ref
        .read(communityHubControllerProvider.notifier)
        .submitPost(regionId: regionId, title: title, body: body);
    final state = ref.read(communityHubControllerProvider);
    if (state.lastRejectionMessage == null) {
      _postTitleController.clear();
      _postBodyController.clear();
    }
  }

  String _messageFor(Object error) {
    if (error is AppFailure) return error.message;
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final cloudState = ref.watch(cloudSyncControllerProvider);
    final communityState = ref.watch(communityHubControllerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFF0D1321),
      appBar: AppBar(
        backgroundColor: const Color(0xFF151E32),
        foregroundColor: const Color(0xFFD4A843),
        leading: BackButton(onPressed: () => context.pop()),
        title: const Text('ONLINE HUB'),
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: const Color(0xFF38BDF8),
          labelColor: const Color(0xFFD4A843),
          unselectedLabelColor: const Color(0xFF8FA3AD),
          tabs: const <Tab>[
            Tab(text: 'ACCOUNT'),
            Tab(text: 'CLOUD SYNC'),
            Tab(text: 'COMMUNITY'),
          ],
        ),
      ),
      body: Stack(
        children: <Widget>[
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[Color(0xFF0D1321), Color(0xFF151E32)],
              ),
            ),
            child: TabBarView(
              controller: _tabs,
              children: <Widget>[
                _AccountSection(
                  session: session,
                  createAccount: _createAccount,
                  isChildAccount: _isChildAccount,
                  parentalConsentGranted: _parentalConsentGranted,
                  usernameController: _usernameController,
                  passwordController: _passwordController,
                  parentEmailController: _parentEmailController,
                  authError: _authError,
                  onCreateAccountChanged: (value) =>
                      setState(() => _createAccount = value),
                  onChildAccountChanged: (value) =>
                      setState(() => _isChildAccount = value),
                  onConsentChanged: (value) =>
                      setState(() => _parentalConsentGranted = value),
                  onSubmit: _submitAuth,
                  onGrantConsent: _grantConsent,
                  onSignOut: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                ),
                _CloudSyncSection(
                  pendingCount: cloudState.pendingCount,
                  lastSyncedAtUtc: cloudState.lastSyncedAtUtc,
                  lastError: cloudState.lastError,
                  isSyncing: cloudState.isSyncing,
                  message: _cloudMessage,
                  onSyncNow: _syncNow,
                  onRestore: _restoreCloud,
                ),
                _CommunitySection(
                  state: communityState,
                  regionFilter: _communityRegionFilter,
                  titleController: _postTitleController,
                  regionController: _postRegionController,
                  bodyController: _postBodyController,
                  onFilterChanged: (region) {
                    setState(() => _communityRegionFilter = region);
                    unawaited(
                      ref
                          .read(communityHubControllerProvider.notifier)
                          .loadPosts(regionId: region),
                    );
                  },
                  onRefresh: () => unawaited(
                    ref
                        .read(communityHubControllerProvider.notifier)
                        .loadPosts(regionId: _communityRegionFilter),
                  ),
                  onSubmit: _submitPost,
                ),
              ],
            ),
          ),
          if (kDebugMode)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Card(
                margin: const EdgeInsets.all(8),
                child: ExpansionTile(
                  key: const Key('online-server-url-tile'),
                  initiallyExpanded: _serverUrlExpanded,
                  onExpansionChanged: (expanded) =>
                      setState(() => _serverUrlExpanded = expanded),
                  title: const Text('Server Endpoint'),
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Wrap(
                            spacing: 8,
                            children: <Widget>[
                              ActionChip(
                                label: const Text('Cloud HTTPS'),
                                onPressed: () => _applyServerUrl(
                                  'https://16-171-136-128.sslip.io',
                                ),
                              ),
                              ActionChip(
                                label: const Text('ADB Localhost'),
                                onPressed: () =>
                                    _applyServerUrl('http://localhost:8080'),
                              ),
                              ActionChip(
                                label: const Text('Emulator'),
                                onPressed: () =>
                                    _applyServerUrl('http://10.0.2.2:8080'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            key: const Key('online-server-url-field'),
                            controller: _serverUrlController,
                            decoration: const InputDecoration(
                              labelText: 'Server Endpoint',
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton(
                            key: const Key('online-server-url-apply-button'),
                            onPressed: () =>
                                _applyServerUrl(_serverUrlController.text),
                            child: const Text('Apply'),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccountSection extends StatelessWidget {
  const _AccountSection({
    required this.session,
    required this.createAccount,
    required this.isChildAccount,
    required this.parentalConsentGranted,
    required this.usernameController,
    required this.passwordController,
    required this.parentEmailController,
    required this.authError,
    required this.onCreateAccountChanged,
    required this.onChildAccountChanged,
    required this.onConsentChanged,
    required this.onSubmit,
    required this.onGrantConsent,
    required this.onSignOut,
  });

  final AuthSession? session;
  final bool createAccount;
  final bool isChildAccount;
  final bool parentalConsentGranted;
  final TextEditingController usernameController;
  final TextEditingController passwordController;
  final TextEditingController parentEmailController;
  final String? authError;
  final ValueChanged<bool> onCreateAccountChanged;
  final ValueChanged<bool> onChildAccountChanged;
  final ValueChanged<bool> onConsentChanged;
  final Future<void> Function() onSubmit;
  final Future<void> Function(bool granted) onGrantConsent;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final currentSession = session;
    if (currentSession != null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Text('Signed in as ${currentSession.username}'),
          const SizedBox(height: 8),
          Text('Session: JWT active'),
          const SizedBox(height: 8),
          Text(
            currentSession.parentalConsentGranted
                ? 'PEGI-7 parental consent: Granted'
                : 'PEGI-7 parental consent: Pending Parental Consent',
          ),
          if (currentSession.isChildAccount &&
              !currentSession.parentalConsentGranted) ...<Widget>[
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => unawaited(onGrantConsent(true)),
              child: const Text('Grant Parental Consent'),
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton(onPressed: onSignOut, child: const Text('Sign Out')),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
      children: <Widget>[
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(value: false, label: Text('Sign In')),
            ButtonSegment<bool>(value: true, label: Text('Create Account')),
          ],
          selected: <bool>{createAccount},
          onSelectionChanged: (selection) {
            onCreateAccountChanged(selection.first);
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: usernameController,
          decoration: const InputDecoration(labelText: 'Username'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: passwordController,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Password'),
        ),
        if (createAccount) ...<Widget>[
          const SizedBox(height: 12),
          SwitchListTile(
            title: const Text('Child Account (Under 13)'),
            value: isChildAccount,
            onChanged: onChildAccountChanged,
          ),
          TextField(
            controller: parentEmailController,
            decoration: const InputDecoration(labelText: 'Parent Email'),
          ),
          CheckboxListTile(
            title: const Text('Parental Consent Granted'),
            value: parentalConsentGranted,
            onChanged: (value) => onConsentChanged(value ?? false),
          ),
        ],
        if (authError != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x33EF4444),
              border: Border.all(color: Colors.redAccent),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              authError!,
              style: const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => unawaited(onSubmit()),
          child: Text(createAccount ? 'Create Account' : 'Sign In'),
        ),
      ],
    );
  }
}

class _CloudSyncSection extends StatelessWidget {
  const _CloudSyncSection({
    required this.pendingCount,
    required this.lastSyncedAtUtc,
    required this.lastError,
    required this.isSyncing,
    required this.message,
    required this.onSyncNow,
    required this.onRestore,
  });

  final int pendingCount;
  final DateTime? lastSyncedAtUtc;
  final String? lastError;
  final bool isSyncing;
  final String? message;
  final Future<void> Function() onSyncNow;
  final Future<void> Function() onRestore;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 64, 16, 16),
      children: <Widget>[
        Text('Pending sync items: $pendingCount'),
        Text(
          'Last synced: ${lastSyncedAtUtc?.toUtc().toIso8601String() ?? 'Never'}',
        ),
        if (lastError != null) Text('Last error: $lastError'),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('online-sync-now-button'),
          onPressed: isSyncing ? null : () => unawaited(onSyncNow()),
          child: Text(isSyncing ? 'Syncing...' : 'Sync Now'),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          key: const Key('online-restore-cloud-button'),
          onPressed: () => unawaited(onRestore()),
          child: const Text('Restore Cloud Backup'),
        ),
        if (message != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(message!),
        ],
      ],
    );
  }
}

class _CommunitySection extends StatelessWidget {
  const _CommunitySection({
    required this.state,
    required this.regionFilter,
    required this.titleController,
    required this.regionController,
    required this.bodyController,
    required this.onFilterChanged,
    required this.onRefresh,
    required this.onSubmit,
  });

  final CommunityHubState state;
  final String? regionFilter;
  final TextEditingController titleController;
  final TextEditingController regionController;
  final TextEditingController bodyController;
  final ValueChanged<String?> onFilterChanged;
  final VoidCallback onRefresh;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Wrap(
          spacing: 8,
          children: <Widget>[
            ChoiceChip(
              label: const Text('All'),
              selected: regionFilter == null,
              onSelected: (_) => onFilterChanged(null),
            ),
            ChoiceChip(
              label: const Text('pathmere_village_1'),
              selected: regionFilter == 'pathmere_village_1',
              onSelected: (_) => onFilterChanged('pathmere_village_1'),
            ),
            ChoiceChip(
              label: const Text('pathmere_village_2'),
              selected: regionFilter == 'pathmere_village_2',
              onSelected: (_) => onFilterChanged('pathmere_village_2'),
            ),
            TextButton(onPressed: onRefresh, child: const Text('Refresh')),
          ],
        ),
        if (state.lastRejectionMessage != null) ...<Widget>[
          const SizedBox(height: 12),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.redAccent.withValues(alpha: 0.15),
              border: Border.all(color: Colors.redAccent),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(state.lastRejectionMessage!),
            ),
          ),
        ],
        if (state.error != null) ...<Widget>[
          const SizedBox(height: 12),
          Text(state.error!, style: const TextStyle(color: Colors.redAccent)),
        ],
        const SizedBox(height: 12),
        if (state.isLoading)
          const Center(child: CircularProgressIndicator())
        else if (state.posts.isEmpty)
          const Text('No strategy tips yet.')
        else
          ...state.posts.map((post) => _PostCard(post: post)),
        const SizedBox(height: 16),
        TextField(
          controller: titleController,
          decoration: const InputDecoration(labelText: 'Title'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: regionController,
          decoration: const InputDecoration(labelText: 'Region ID'),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: bodyController,
          minLines: 3,
          maxLines: 5,
          decoration: const InputDecoration(labelText: 'Body'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => unawaited(onSubmit()),
          child: const Text('Post Tip'),
        ),
      ],
    );
  }
}

class _PostCard extends StatelessWidget {
  const _PostCard({required this.post});

  final CommunityPost post;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              post.title,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text('${post.authorUsername} • ${post.regionId}'),
            const SizedBox(height: 8),
            Text(post.body),
          ],
        ),
      ),
    );
  }
}
