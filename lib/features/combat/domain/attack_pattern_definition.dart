/// One projectile scheduled during an enemy dodge-box attack.
///
/// Coordinates are in the dodge-box's centered coordinate space. Spawns and
/// velocities are authored data so the simulation remains deterministic.
final class DodgeProjectileSpawn {
  DodgeProjectileSpawn({
    required this.spawnTimeSeconds,
    required this.startX,
    required this.startY,
    required this.velocityX,
    required this.velocityY,
    required this.radius,
  }) {
    if (!spawnTimeSeconds.isFinite || spawnTimeSeconds < 0) {
      throw ArgumentError.value(
        spawnTimeSeconds,
        'spawnTimeSeconds',
        'must be finite and non-negative',
      );
    }
    if (!startX.isFinite || !startY.isFinite) {
      throw ArgumentError('Projectile start coordinates must be finite.');
    }
    if (!velocityX.isFinite || !velocityY.isFinite) {
      throw ArgumentError('Projectile velocity must be finite.');
    }
    if (!radius.isFinite || radius <= 0) {
      throw ArgumentError.value(
        radius,
        'radius',
        'must be positive and finite',
      );
    }
  }

  final double spawnTimeSeconds;
  final double startX;
  final double startY;
  final double velocityX;
  final double velocityY;
  final double radius;

  @override
  bool operator ==(Object other) =>
      other is DodgeProjectileSpawn &&
      other.spawnTimeSeconds == spawnTimeSeconds &&
      other.startX == startX &&
      other.startY == startY &&
      other.velocityX == velocityX &&
      other.velocityY == velocityY &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(
    spawnTimeSeconds,
    startX,
    startY,
    velocityX,
    velocityY,
    radius,
  );

  @override
  String toString() =>
      'DodgeProjectileSpawn(t: $spawnTimeSeconds, x: $startX, y: $startY)';
}

/// A complete deterministic enemy attack pattern for the dodge-box phase.
final class AttackPatternDefinition {
  AttackPatternDefinition({
    required String id,
    required this.durationSeconds,
    required this.boxWidth,
    required this.boxHeight,
    required this.projectileDamage,
    required this.invulnerabilitySeconds,
    required Iterable<DodgeProjectileSpawn> projectiles,
  }) : id = id.trim(),
       _projectiles = List<DodgeProjectileSpawn>.unmodifiable(projectiles) {
    if (this.id.isEmpty) {
      throw ArgumentError.value(id, 'id', 'must not be empty');
    }
    if (!durationSeconds.isFinite || durationSeconds <= 0) {
      throw ArgumentError.value(
        durationSeconds,
        'durationSeconds',
        'must be positive and finite',
      );
    }
    if (!boxWidth.isFinite || boxWidth <= 0) {
      throw ArgumentError.value(
        boxWidth,
        'boxWidth',
        'must be positive and finite',
      );
    }
    if (!boxHeight.isFinite || boxHeight <= 0) {
      throw ArgumentError.value(
        boxHeight,
        'boxHeight',
        'must be positive and finite',
      );
    }
    if (projectileDamage <= 0) {
      throw ArgumentError.value(
        projectileDamage,
        'projectileDamage',
        'must be positive',
      );
    }
    if (!invulnerabilitySeconds.isFinite || invulnerabilitySeconds < 0) {
      throw ArgumentError.value(
        invulnerabilitySeconds,
        'invulnerabilitySeconds',
        'must be finite and non-negative',
      );
    }
    if (_projectiles.isEmpty) {
      throw ArgumentError.value(
        projectiles,
        'projectiles',
        'must not be empty',
      );
    }
  }

  final String id;
  final double durationSeconds;
  final double boxWidth;
  final double boxHeight;
  final int projectileDamage;
  final double invulnerabilitySeconds;
  final List<DodgeProjectileSpawn> _projectiles;

  List<DodgeProjectileSpawn> get projectiles => _projectiles;

  @override
  bool operator ==(Object other) {
    if (other is! AttackPatternDefinition ||
        other.id != id ||
        other.durationSeconds != durationSeconds ||
        other.boxWidth != boxWidth ||
        other.boxHeight != boxHeight ||
        other.projectileDamage != projectileDamage ||
        other.invulnerabilitySeconds != invulnerabilitySeconds ||
        other._projectiles.length != _projectiles.length) {
      return false;
    }
    for (var index = 0; index < _projectiles.length; index++) {
      if (other._projectiles[index] != _projectiles[index]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    id,
    durationSeconds,
    boxWidth,
    boxHeight,
    projectileDamage,
    invulnerabilitySeconds,
    Object.hashAll(_projectiles),
  );

  @override
  String toString() => 'AttackPatternDefinition($id)';
}
