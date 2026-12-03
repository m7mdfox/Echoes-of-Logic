import 'world_definition.dart';

/// Validates a concrete player collision body against a world definition.
///
/// The rectangle must be the one the simulation will actually use, reconstructed
/// from the player's stored position. Flame's `Vector2` stores Float32
/// components, so a requested double spawn can be stored slightly differently;
/// validating the stored geometry is what keeps the collision resolver's
/// "the body starts outside obstacles" precondition true.
///
/// The validator deliberately does not know about `PlayerComponent`: callers
/// pass the already computed rectangle edges, so the domain layer stays
/// independent of `dart:ui`, Flame and UI code.
final class PlayerSpawnValidator {
  const PlayerSpawnValidator();

  /// Throws [ArgumentError] when the body described by [left], [top], [right]
  /// and [bottom] is not fully inside [definition]'s world bounds or overlaps
  /// one of its solid areas.
  ///
  /// Touching a boundary or a solid edge is allowed; only penetration is
  /// rejected. Nothing is relocated: an invalid spawn is a configuration error.
  void validateBody({
    required WorldDefinition definition,
    required double left,
    required double top,
    required double right,
    required double bottom,
  }) {
    if (!left.isFinite ||
        !top.isFinite ||
        !right.isFinite ||
        !bottom.isFinite) {
      throw ArgumentError('The player collision body must have finite edges.');
    }
    if (right <= left) {
      throw ArgumentError.value(
        right,
        'right',
        'must be greater than left ($left)',
      );
    }
    if (bottom <= top) {
      throw ArgumentError.value(
        bottom,
        'bottom',
        'must be greater than top ($top)',
      );
    }

    final bounds = definition.bounds;
    if (left < bounds.left ||
        right > bounds.right ||
        top < bounds.top ||
        bottom > bounds.bottom) {
      throw ArgumentError(
        'The player collision body lies outside the world bounds of '
        '${definition.id}.',
      );
    }

    for (final area in definition.solidAreas) {
      final overlaps =
          left < area.right &&
          right > area.left &&
          top < area.bottom &&
          bottom > area.top;
      if (overlaps) {
        throw ArgumentError(
          'The player collision body overlaps solid area $area '
          'in world ${definition.id}.',
        );
      }
    }
  }
}
