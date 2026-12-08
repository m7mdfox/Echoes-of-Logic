import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/battle_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('start loops the track once and never overlaps', () async {
    final player = RecordingLoopingTrackPlayer();
    final soundtrack = BattleSoundtrack(player: player);

    await soundtrack.start();
    await soundtrack.start();

    expect(player.prepareCalls, 1, reason: 'loop mode is configured once');
    expect(player.playCalls, 1, reason: 'rebuilds must not restart the track');
    expect(soundtrack.isPlaying, isTrue);

    await soundtrack.dispose();
  });

  test('stop is idempotent and allows a later battle to start again', () async {
    final player = RecordingLoopingTrackPlayer();
    final soundtrack = BattleSoundtrack(player: player);

    await soundtrack.start();
    await soundtrack.stop();
    await soundtrack.stop();

    expect(player.stopCalls, 1);
    expect(soundtrack.isPlaying, isFalse);

    await soundtrack.start();
    expect(player.playCalls, 2);
    expect(player.prepareCalls, 1, reason: 'the backend stays prepared');

    await soundtrack.dispose();
  });

  test('stops on its own when the player never started it', () async {
    final player = RecordingLoopingTrackPlayer();
    final soundtrack = BattleSoundtrack(player: player);

    await soundtrack.stop();

    expect(player.stopCalls, 0);
    await soundtrack.dispose();
  });

  test(
    'pauses when the app leaves the foreground and resumes on return',
    () async {
      final player = RecordingLoopingTrackPlayer();
      final soundtrack = BattleSoundtrack(player: player);

      await soundtrack.start();

      soundtrack.didChangeAppLifecycleState(AppLifecycleState.paused);
      await Future<void>.delayed(Duration.zero);
      expect(player.pauseCalls, 1);

      soundtrack.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(player.resumeCalls, 1);

      soundtrack.didChangeAppLifecycleState(AppLifecycleState.detached);
      await Future<void>.delayed(Duration.zero);
      expect(player.stopCalls, 1);

      await soundtrack.dispose();
    },
  );

  test('dispose releases the backend once', () async {
    final player = RecordingLoopingTrackPlayer();
    final soundtrack = BattleSoundtrack(player: player);

    await soundtrack.start();
    await soundtrack.dispose();
    await soundtrack.dispose();
    await soundtrack.start();

    expect(player.disposeCalls, 1);
    expect(player.playCalls, 1, reason: 'a disposed soundtrack never restarts');
  });
}
