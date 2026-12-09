import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

/// Minimal playback contract for a looping music track.
///
/// Kept separate from `audioplayers` so a soundtrack's lifecycle (loop setup,
/// single start, single stop, dispose) can be unit tested without a native audio
/// backend.
abstract interface class LoopingTrackPlayer {
  /// Configures the backend for gapless looping and a full volume.
  Future<void> prepare();

  /// Starts (or restarts) the track from the beginning.
  Future<void> play();

  Future<void> pause();

  Future<void> resume();

  Future<void> stop();

  Future<void> dispose();
}

/// [LoopingTrackPlayer] backed by `audioplayers`.
final class AudioplayersLoopingTrackPlayer implements LoopingTrackPlayer {
  AudioplayersLoopingTrackPlayer({
    required this.assetSource,
    AudioPlayer? player,
  }) : _player = player ?? AudioPlayer();

  /// [AssetSource] path, relative to the `assets/` directory.
  final String assetSource;

  final AudioPlayer _player;

  @override
  Future<void> prepare() async {
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.setVolume(1);
  }

  @override
  Future<void> play() => _player.play(AssetSource(assetSource), volume: 1);

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> resume() => _player.resume();

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}

/// One looping music track with a shared, tested lifecycle.
///
/// Lifecycle rules this type guarantees:
/// - [start] is idempotent: calling it again (a widget rebuild, a phase change)
///   never restarts or doubles the track.
/// - One backend player owns the track, so two instances cannot overlap.
/// - [stop] is idempotent and stops the track without releasing the player, so a
///   later visit can start it again.
/// - Playback pauses while the app is not in the foreground and resumes when it
///   returns.
///
/// Audio is best-effort: a host without an audio backend still runs the game.
class LoopingSoundtrack with WidgetsBindingObserver {
  LoopingSoundtrack({required this.trackSource, LoopingTrackPlayer? player})
    : _player =
          player ?? AudioplayersLoopingTrackPlayer(assetSource: trackSource);

  /// [AssetSource] path, relative to the `assets/` directory.
  final String trackSource;

  final LoopingTrackPlayer _player;

  bool _prepared = false;
  bool _playing = false;
  bool _observing = false;
  bool _interrupted = false;
  bool _disposed = false;

  /// Whether this soundtrack is currently responsible for playing the track.
  bool get isPlaying => _playing;

  /// Starts the track from the beginning, once per visit.
  Future<void> start() async {
    if (_disposed || _playing) {
      return;
    }
    _playing = true;
    _observeLifecycle();
    try {
      if (!_prepared) {
        await _player.prepare();
        _prepared = true;
      }
      await _player.play();
      // The app may have been backgrounded while the player warmed up; never
      // leave music running behind another app.
      if (_interrupted) {
        await _player.pause();
      }
    } catch (error, stackTrace) {
      // Audio is non-essential; never block the screen on a playback failure.
      debugPrint('LoopingSoundtrack.start failed: $error\n$stackTrace');
    }
  }

  /// Stops the track when the player leaves the screen that owns it.
  Future<void> stop() async {
    if (_disposed || !_playing) {
      return;
    }
    _playing = false;
    _interrupted = false;
    _stopObserving();
    try {
      await _player.stop();
    } catch (_) {
      // A failing audio backend must not block leaving the screen.
    }
  }

  /// Pauses playback, remembering that it should resume in the foreground.
  Future<void> pause() async {
    if (_disposed || !_playing || _interrupted) {
      return;
    }
    _interrupted = true;
    try {
      await _player.pause();
    } catch (_) {
      // Lifecycle handling must not depend on a working audio backend.
    }
  }

  /// Resumes playback after [pause].
  Future<void> resume() async {
    if (_disposed || !_playing || !_interrupted) {
      return;
    }
    _interrupted = false;
    try {
      await _player.resume();
    } catch (_) {
      // Lifecycle handling must not depend on a working audio backend.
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
        unawaited(stop());
    }
  }

  /// Stops playback and releases the native player.
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _playing = false;
    _stopObserving();
    try {
      await _player.dispose();
    } catch (_) {
      // Releasing the native player is best-effort.
    }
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
