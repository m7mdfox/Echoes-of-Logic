import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

/// Looping soundtrack for the opening sequence and main menu.
///
/// Playback is best-effort: on hosts without an audio backend the visual
/// sequence still runs. The player is kept alive by the application provider so
/// the music survives the opening overlay being removed and only stops when the
/// player starts the game.
///
/// The soundtrack only plays while the app is in the foreground. The observer
/// pauses it when the app is inactive, backgrounded or locked, resumes it when
/// the app comes back, and releases the player when the app is detached.
class OpeningSoundtrack with WidgetsBindingObserver {
  OpeningSoundtrack({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  /// [AssetSource] paths are relative to the `assets/` directory.
  static const String assetPath = 'audio/music/Dark Sanctuary.mp3';

  final AudioPlayer _player;

  bool _started = false;
  bool _observing = false;
  bool _fadingOut = false;
  bool _stopped = false;
  bool _interrupted = false;
  bool _disposed = false;

  /// Starts the soundtrack once and loops it for the whole menu.
  Future<void> start() async {
    if (_started || _disposed) {
      return;
    }
    _started = true;
    _observeLifecycle();
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(1);
      await _player.play(AssetSource(assetPath));
      // The app may have gone to the background while the player was warming
      // up; never leave audio running behind another app.
      if (_interrupted) {
        await _player.pause();
      }
    } catch (error, stackTrace) {
      // Audio is non-essential; never block the UI on a playback failure.
      debugPrint('OpeningSoundtrack.start failed: $error\n$stackTrace');
    }
  }

  /// Pauses playback, remembering that it should resume in the foreground.
  Future<void> pause() async {
    if (_disposed || !_started || _interrupted) {
      return;
    }
    _interrupted = true;
    try {
      await _player.pause();
    } catch (_) {
      // A failing audio backend must not affect the app lifecycle handling.
    }
  }

  /// Resumes playback after [pause], unless START GAME already faded it out.
  Future<void> resume() async {
    if (_disposed || !_started || !_interrupted) {
      return;
    }
    _interrupted = false;
    if (_fadingOut || _stopped) {
      return;
    }
    try {
      await _player.resume();
    } catch (_) {
      // A failing audio backend must not affect the app lifecycle handling.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        unawaited(resume());
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        unawaited(pause());
      case AppLifecycleState.detached:
        unawaited(_release());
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
    _stopped = true;
    _stopObserving();
  }

  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _stopObserving();
    try {
      await _player.dispose();
    } catch (_) {
      // Releasing the native player is best-effort.
    }
  }

  /// Stops playback and releases the native player when the app is torn down.
  Future<void> _release() async {
    if (_disposed) {
      return;
    }
    _stopped = true;
    try {
      await _player.stop();
    } catch (_) {
      // The player may already be gone while the app is detaching.
    }
    await dispose();
  }

  void _observeLifecycle() {
    if (_observing || _disposed) {
      return;
    }
    _observing = true;
    WidgetsBinding.instance.addObserver(this);
  }

  void _stopObserving() {
    if (!_observing) {
      return;
    }
    _observing = false;
    WidgetsBinding.instance.removeObserver(this);
  }
}
