/// One frame rectangle inside a character sprite atlas.
///
/// This is decoded metadata only: it describes where a frame lives and how long
/// it lasts. It does not open, decode or depend on a PNG file, and it carries
/// no rendering or engine type.
final class CharacterAtlasFrame {
  CharacterAtlasFrame({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.durationMs,
  }) {
    if (left < 0) {
      throw ArgumentError.value(left, 'left', 'must not be negative');
    }
    if (top < 0) {
      throw ArgumentError.value(top, 'top', 'must not be negative');
    }
    if (width <= 0) {
      throw ArgumentError.value(width, 'width', 'must be positive');
    }
    if (height <= 0) {
      throw ArgumentError.value(height, 'height', 'must be positive');
    }
    if (durationMs <= 0) {
      throw ArgumentError.value(durationMs, 'durationMs', 'must be positive');
    }
  }

  /// Frame origin in atlas pixels, measured from the atlas top-left corner.
  final int left;
  final int top;
  final int width;
  final int height;

  /// Frame duration in milliseconds as authored in the atlas.
  final int durationMs;

  int get right => left + width;
  int get bottom => top + height;

  @override
  bool operator ==(Object other) =>
      other is CharacterAtlasFrame &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height &&
      other.durationMs == durationMs;

  @override
  int get hashCode => Object.hash(left, top, width, height, durationMs);

  @override
  String toString() =>
      'CharacterAtlasFrame($left, $top, $width x $height, ${durationMs}ms)';
}
