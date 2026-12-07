import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/filters/pegi7_content_filter.dart';
import '../../../data/repositories/drift_offline_sync_repository.dart';
import '../domain/community_post.dart';
import '../domain/online_repository.dart';

final class CommunityHubState {
  const CommunityHubState({
    this.isLoading = false,
    this.posts = const <CommunityPost>[],
    this.error,
    this.lastRejectionMessage,
  });

  final bool isLoading;
  final List<CommunityPost> posts;
  final String? error;
  final String? lastRejectionMessage;

  CommunityHubState copyWith({
    bool? isLoading,
    List<CommunityPost>? posts,
    String? error,
    bool clearError = false,
    String? lastRejectionMessage,
    bool clearRejection = false,
  }) {
    return CommunityHubState(
      isLoading: isLoading ?? this.isLoading,
      posts: posts ?? this.posts,
      error: clearError ? null : (error ?? this.error),
      lastRejectionMessage: clearRejection
          ? null
          : (lastRejectionMessage ?? this.lastRejectionMessage),
    );
  }
}

final class CommunityHubController extends Notifier<CommunityHubState> {
  @override
  CommunityHubState build() => const CommunityHubState();

  OnlineRepository get _online => ref.read(onlineRepositoryProvider);
  OfflineSyncRepository get _sync => ref.read(offlineSyncRepositoryProvider);

  Future<void> loadPosts({String? regionId}) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final posts = await _online.fetchCommunityPosts(regionId: regionId);
      state = state.copyWith(isLoading: false, posts: posts, clearError: true);
    } catch (error) {
      state = state.copyWith(isLoading: false, error: error.toString());
    }
  }

  Future<void> submitPost({
    required String regionId,
    required String title,
    required String body,
  }) async {
    final verdict = const Pegi7ContentFilter().check('$title\n$body');
    if (!verdict.allowed) {
      state = state.copyWith(lastRejectionMessage: verdict.warningMessage);
      return;
    }
    state = state.copyWith(clearRejection: true);
    final session = ref.read(authControllerProvider);
    if (session != null) {
      try {
        final post = await _online.submitCommunityPost(
          token: session.token,
          regionId: regionId,
          title: title,
          body: body,
        );
        state = state.copyWith(posts: <CommunityPost>[post, ...state.posts]);
        return;
      } catch (_) {
        // Fall through to offline queue.
      }
    }
    await _sync.enqueueCommunityPostDraft(
      regionId: regionId,
      title: title,
      body: body,
    );
    await ref.read(cloudSyncControllerProvider.notifier).refreshPendingCount();
  }
}
