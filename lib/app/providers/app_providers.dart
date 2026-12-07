import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../services/audio/opening_soundtrack.dart';
import '../router/app_router.dart';

/// Application-level navigation graph.
///
/// Kept in a provider so tests can override it and so the router is disposed
/// with the application scope.
final appRouterProvider = Provider<GoRouter>((ref) {
  final router = createAppRouter();
  ref.onDispose(router.dispose);
  return router;
});

/// Soundtrack shared by the opening sequence and the main menu.
///
/// Lives at application scope so the music is not restarted or interrupted when
/// the opening overlay disappears.
final openingSoundtrackProvider = Provider<OpeningSoundtrack>((ref) {
  final soundtrack = OpeningSoundtrack();
  ref.onDispose(() => soundtrack.dispose());
  return soundtrack;
});

/// Whether the ten-second opening has already played in this app session.
///
/// Prevents the sequence from replaying when navigating back to the menu.
final openingSequenceCompletedProvider =
    NotifierProvider<OpeningSequenceCompleted, bool>(
      OpeningSequenceCompleted.new,
    );

class OpeningSequenceCompleted extends Notifier<bool> {
  @override
  bool build() => false;

  void complete() => state = true;
}
