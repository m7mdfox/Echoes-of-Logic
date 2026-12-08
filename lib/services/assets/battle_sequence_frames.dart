import 'dart:ui' as ui;

/// One decoded, owned battle animation strip.
///
/// The battle stage animates two supplied PNG sequences (the looping purple grid
/// background and the battle-box flourish). Decoding every authored frame at its
/// native size would cost hundreds of megabytes, so the loader samples and/or
/// downscales them before they reach this object; this class only owns and
/// indexes whatever it was given.
///
/// Ownership: the instance owns the decoded images and is the single disposal
/// entry point. Disposal is idempotent, and no frame may be drawn afterwards
/// because a disposed [ui.Image] cannot be used.
final class BattleSequenceFrames {
  BattleSequenceFrames({
    required String id,
    required Iterable<ui.Image> frames,
    required this.frameDuration,
  }) : id = id.trim(),
       _frames = List<ui.Image>.unmodifiable(frames) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (_frames.isEmpty) {
      throw ArgumentError.value(frames, 'frames', 'must not be empty');
    }
    if (frameDuration <= Duration.zero) {
      throw ArgumentError.value(
        frameDuration,
        'frameDuration',
        'must be positive',
      );
    }
  }

  /// Diagnostic identity of the strip, used by tests and logs.
  final String id;

  /// How long one frame stays on screen.
  final Duration frameDuration;

  final List<ui.Image> _frames;

  bool _disposed = false;

  List<ui.Image> get frames => _frames;

  int get frameCount => _frames.length;

  /// Duration of one complete pass over the strip.
  Duration get totalDuration =>
      Duration(microseconds: frameDuration.inMicroseconds * _frames.length);

  bool get isDisposed => _disposed;

  /// Frame at [index], clamped to the strip.
  ui.Image frameAt(int index) {
    _ensureNotDisposed();
    return _frames[index.clamp(0, _frames.length - 1)];
  }

  /// Frame for a normalized [progress] in `[0, 1)`.
  ui.Image frameAtProgress(double progress) {
    final clamped = progress.isFinite ? progress.clamp(0.0, 0.999999) : 0.0;
    return frameAt((clamped * _frames.length).floor());
  }

  /// Releases every decoded image. Idempotent.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final frame in _frames) {
      frame.dispose();
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw StateError('BattleSequenceFrames "$id" has been disposed.');
    }
  }

  @override
  String toString() =>
      'BattleSequenceFrames($id, ${_frames.length} frames, $frameDuration)';
}
