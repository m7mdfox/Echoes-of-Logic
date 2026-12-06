import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Looping soundtrack for the opening sequence and main menu.
///
/// Playback is best-effort: on hosts without an audio backend the visual
/// sequence still runs. The player is kept alive by the application provider so
/// the music survives the opening overlay being removed and only stops when the
/// player starts the game.
class OpeningSoundtrack {
  OpeningSoundtrack({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  /// [AssetSource] paths are relative to the `assets/` directory.
  static const String assetPath = 'audio/music/Dark Sanctuary.mp3';

  final AudioPlayer _player;

  bool _started = false;
  bool _fadingOut = false;
  bool _disposed = false;

  /// Starts the soundtrack once and loops it for the whole menu.
  Future<void> start() async {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(1);
      await _player.play(AssetSource(assetPath));
    } catch (error, stackTrace) {
      // Audio is non-essential; never block the UI on a playback failure.
      debugPrint('OpeningSoundtrack.start failed: $error\n$stackTrace');
    }
  }

  /// Fades the music to silence, then stops it.
  Future<void> fadeOut({
    Duration duration = const Duration(milliseconds: 1500),
    int steps = 30,
  }) async {
    if (_disposed || _fadingOut || !_started) {
      return;
    }
    _fadingOut = true;
    final stepDuration = Duration(
      microseconds: duration.inMicroseconds ~/ steps,
    );
    try {
      for (var step = steps; step >= 0; step--) {
        await _player.setVolume(step / steps);
        await Future<void>.delayed(stepDuration);
      }
      await _player.stop();
    } catch (_) {
      // A failing audio backend must not block the transition into gameplay.
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    try {
      await _player.dispose();
    } catch (_) {
      // Releasing the native player is best-effort.
    }
  }
}
