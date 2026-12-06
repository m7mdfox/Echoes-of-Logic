/// Phases of the black overlay used while switching scenes.
///
/// The order is deliberate: the world is only swapped while [awaitingScene],
/// which is reached when the screen is completely black.
enum SceneFadePhase { idle, fadingOut, awaitingScene, fadingIn }

/// Pure, frame-rate-independent fade timeline for scene transitions.
///
/// The opacity moves from 0 to 1 during [fadeOutDuration], holds at 1 while the
/// destination scene is loaded and installed ([awaitingScene]), then moves from
/// 1 back to 0 during [fadeInDuration]. The class owns no Flame or Flutter
/// types, so it can be unit-tested without a game loop.
final class SceneFade {
  SceneFade({
    this.fadeOutDuration = const Duration(milliseconds: 400),
    this.fadeInDuration = const Duration(milliseconds: 400),
  }) {
    if (fadeOutDuration <= Duration.zero) {
      throw ArgumentError.value(
        fadeOutDuration,
        'fadeOutDuration',
        'must be positive',
      );
    }
    if (fadeInDuration <= Duration.zero) {
      throw ArgumentError.value(
        fadeInDuration,
        'fadeInDuration',
        'must be positive',
      );
    }
  }

  final Duration fadeOutDuration;
  final Duration fadeInDuration;

  SceneFadePhase _phase = SceneFadePhase.idle;
  double _opacity = 0;
  double _elapsed = 0;
  double _fadeInFromOpacity = 1;

  SceneFadePhase get phase => _phase;

  /// Current overlay opacity in the 0..1 range.
  double get opacity => _opacity;

  /// Whether a transition is running (including the black hold).
  bool get isActive => _phase != SceneFadePhase.idle;

  /// Whether the screen is completely black and the scene may be swapped.
  bool get isAwaitingScene => _phase == SceneFadePhase.awaitingScene;

  double get _fadeOutSeconds =>
      fadeOutDuration.inMicroseconds / Duration.microsecondsPerSecond;

  double get _fadeInSeconds =>
      fadeInDuration.inMicroseconds / Duration.microsecondsPerSecond;

  /// Starts a new transition. Ignored while one is already running.
  void start() {
    if (isActive) {
      return;
    }
    _phase = SceneFadePhase.fadingOut;
    _opacity = 0;
    _elapsed = 0;
  }

  /// Advances the timeline by [dt] seconds.
  ///
  /// Zero, negative and non-finite deltas are ignored so a stalled or malformed
  /// frame cannot corrupt the transition.
  void update(double dt) {
    if (!dt.isFinite || dt <= 0) {
      return;
    }

    switch (_phase) {
      case SceneFadePhase.idle:
      case SceneFadePhase.awaitingScene:
        return;
      case SceneFadePhase.fadingOut:
        _elapsed += dt;
        _opacity = (_elapsed / _fadeOutSeconds).clamp(0.0, 1.0);
        if (_opacity >= 1) {
          _opacity = 1;
          _phase = SceneFadePhase.awaitingScene;
        }
      case SceneFadePhase.fadingIn:
        _elapsed += dt;
        final progress = (_elapsed / _fadeInSeconds).clamp(0.0, 1.0);
        _opacity = _fadeInFromOpacity * (1 - progress);
        if (progress >= 1) {
          _opacity = 0;
          _phase = SceneFadePhase.idle;
        }
    }
  }

  /// Begins fading the (new) scene back in from full black.
  void reveal() {
    if (_phase != SceneFadePhase.awaitingScene) {
      return;
    }
    _beginFadeIn();
  }

  /// Aborts the transition and fades the current scene back in.
  ///
  /// Used when the destination cannot be prepared; the player must never be
  /// stranded on a black screen.
  void cancel() {
    if (_phase == SceneFadePhase.fadingOut ||
        _phase == SceneFadePhase.awaitingScene) {
      _beginFadeIn();
    }
  }

  void _beginFadeIn() {
    _phase = SceneFadePhase.fadingIn;
    _fadeInFromOpacity = _opacity;
    _elapsed = 0;
  }
}
