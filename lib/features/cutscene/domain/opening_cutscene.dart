/// Pure-Dart description of the opening cutscene sequence and stage layout.
///
/// The engine owns playback timing and rendering; these values and pure
/// interpolation helpers keep the scene geometry and durations testable without
/// Flutter or Flame. All positions are in the 904x384 scene space of
/// `opening.png`, which preserves the background's aspect ratio.
enum OpeningCutscenePhase {
  turinCharge,
  portalOpening,
  protagonistEmerging,
  portalClosing,
  dialogue,
  walking,
  arrived,
}

/// Timeline, layout and content identity of the opening cutscene.
abstract final class OpeningCutsceneTimeline {
  /// Native scene size of the existing `opening.png` background.
  static const double sceneWidth = 904;
  static const double sceneHeight = 384;

  /// Top edge of the grass band in the background. Characters stand below it.
  static const double grassTop = 303;

  /// Shared feet baseline used to keep both characters on the grass.
  static const double groundY = 370;

  /// Turin stands on the grass left of the portal position.
  static const double turinStartX = 490;
  static const double turinFinalX = 50;
  static const double turinCenterY = 338;

  /// The portal opens on the grass to Turin's right.
  static const double portalX = 600;

  /// The protagonist arrives at the portal and stops to the right of Turin.
  static const double protagonistStartX = portalX;
  static const double protagonistFinalX = 160;
  static const double protagonistCenterY = 349;

  /// Turin plays the existing 14-frame charge reaction at 100 ms per frame.
  static const double turinChargeSeconds = 1.4;
  static const double portalOpeningSeconds = 1.0;
  static const double protagonistEmergingSeconds = 0.8;
  static const double portalClosingSeconds = 0.7;
  static const double walkingSeconds = 4.0;

  /// Authored dialogue sequence shown after the portal closes.
  static const String dialogueId = 'opening_cutscene';

  /// Clamps a progress value to the closed unit interval.
  static double clampProgress(double value) {
    if (value <= 0) {
      return 0;
    }
    if (value >= 1) {
      return 1;
    }
    return value;
  }

  /// Turin's horizontal position at walking [progress].
  static double turinXAt(double progress) {
    final t = clampProgress(progress);
    return turinStartX + (turinFinalX - turinStartX) * t;
  }

  /// The protagonist's horizontal position at walking [progress].
  static double protagonistXAt(double progress) {
    final t = clampProgress(progress);
    return protagonistStartX + (protagonistFinalX - protagonistStartX) * t;
  }
}
