import 'dart:math' as math;

import 'attack_pattern_definition.dart';

/// One live projectile inside the dodge-box simulation.
final class DodgeProjectileState {
  const DodgeProjectileState({
    required this.id,
    required this.x,
    required this.y,
    required this.radius,
  });

  final int id;
  final double x;
  final double y;
  final double radius;

  @override
  String toString() => 'DodgeProjectileState($id, $x, $y)';
}

/// Deterministic dodge-box physics.
///
/// The soul is moved by an analog input vector, projectiles spawn from authored
/// schedules, and circle collisions respect an invulnerability window. Rendering
/// is deliberately absent: a Flame arena mirrors this state each frame.
final class DodgeSimulation {
  DodgeSimulation({
    required this.boxWidth,
    required this.boxHeight,
    required this.durationSeconds,
    required this.invulnerabilitySeconds,
    required Iterable<DodgeProjectileSpawn> projectiles,
    this.soulRadius = 7,
    this.soulSpeed = 160,
  }) : _projectileSpawns = List<DodgeProjectileSpawn>.unmodifiable(
         projectiles,
       ) {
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
    if (!durationSeconds.isFinite || durationSeconds <= 0) {
      throw ArgumentError.value(
        durationSeconds,
        'durationSeconds',
        'must be positive and finite',
      );
    }
    if (!invulnerabilitySeconds.isFinite || invulnerabilitySeconds < 0) {
      throw ArgumentError.value(
        invulnerabilitySeconds,
        'invulnerabilitySeconds',
        'must be finite and non-negative',
      );
    }
    if (!soulRadius.isFinite || soulRadius <= 0) {
      throw ArgumentError.value(
        soulRadius,
        'soulRadius',
        'must be positive and finite',
      );
    }
    if (boxWidth <= soulRadius * 2 || boxHeight <= soulRadius * 2) {
      throw ArgumentError('The dodge box must be larger than the soul.');
    }
    if (!soulSpeed.isFinite || soulSpeed < 0) {
      throw ArgumentError.value(
        soulSpeed,
        'soulSpeed',
        'must be finite and non-negative',
      );
    }
  }

  factory DodgeSimulation.fromPattern(AttackPatternDefinition pattern) {
    return DodgeSimulation(
      boxWidth: pattern.boxWidth,
      boxHeight: pattern.boxHeight,
      durationSeconds: pattern.durationSeconds,
      invulnerabilitySeconds: pattern.invulnerabilitySeconds,
      projectiles: pattern.projectiles,
    );
  }

  final double boxWidth;
  final double boxHeight;
  final double durationSeconds;
  final double invulnerabilitySeconds;
  final double soulRadius;
  final double soulSpeed;
  final List<DodgeProjectileSpawn> _projectileSpawns;

  double _soulX = 0;
  double _soulY = 0;
  double _elapsedSeconds = 0;
  double _invulnerabilityRemaining = 0;
  int _hitsTaken = 0;
  bool _isFinished = false;
  final Set<int> _spawnedProjectileIndexes = <int>{};
  List<DodgeProjectileState> _projectiles = const <DodgeProjectileState>[];

  double get soulX => _soulX;
  double get soulY => _soulY;
  double get elapsedSeconds => _elapsedSeconds;
  double get invulnerabilityRemaining => _invulnerabilityRemaining;
  int get hitsTaken => _hitsTaken;
  bool get isFinished => _isFinished;
  List<DodgeProjectileState> get activeProjectiles => _projectiles;

  /// Advances the arena by [dt] seconds.
  ///
  /// Input is analog: vectors shorter than one preserve their magnitude, while
  /// longer vectors are normalized so diagonal movement is not faster.
  void step(double dt, {required double inputX, required double inputY}) {
    if (_isFinished || dt <= 0) {
      return;
    }

    _elapsedSeconds += dt;
    _moveSoul(dt, inputX, inputY);
    _spawnProjectiles();
    _moveProjectiles(dt);
    _resolveCollisions(dt);

    if (_elapsedSeconds >= durationSeconds) {
      _isFinished = true;
    }
  }

  void _moveSoul(double dt, double inputX, double inputY) {
    if (!inputX.isFinite || !inputY.isFinite) {
      return;
    }
    var x = inputX;
    var y = inputY;
    final length = math.sqrt(x * x + y * y);
    if (length == 0) {
      return;
    }
    if (length > 1) {
      x /= length;
      y /= length;
    }
    _soulX += x * soulSpeed * dt;
    _soulY += y * soulSpeed * dt;
    _clampSoul();
  }

  void _clampSoul() {
    final minX = -boxWidth / 2 + soulRadius;
    final maxX = boxWidth / 2 - soulRadius;
    final minY = -boxHeight / 2 + soulRadius;
    final maxY = boxHeight / 2 - soulRadius;
    _soulX = _soulX.clamp(minX, maxX);
    _soulY = _soulY.clamp(minY, maxY);
  }

  void _spawnProjectiles() {
    final spawned = <DodgeProjectileState>[..._projectiles];
    for (var index = 0; index < _projectileSpawns.length; index++) {
      final spawn = _projectileSpawns[index];
      if (spawn.spawnTimeSeconds <= _elapsedSeconds &&
          _spawnedProjectileIndexes.add(index)) {
        spawned.add(
          DodgeProjectileState(
            id: index,
            x: spawn.startX,
            y: spawn.startY,
            radius: spawn.radius,
          ),
        );
      }
    }
    _projectiles = spawned;
  }

  void _moveProjectiles(double dt) {
    if (_projectiles.isEmpty) {
      return;
    }
    _projectiles = <DodgeProjectileState>[
      for (final projectile in _projectiles)
        DodgeProjectileState(
          id: projectile.id,
          x: projectile.x + _projectileSpawns[projectile.id].velocityX * dt,
          y: projectile.y + _projectileSpawns[projectile.id].velocityY * dt,
          radius: projectile.radius,
        ),
    ];
  }

  void _resolveCollisions(double dt) {
    _invulnerabilityRemaining = math.max(0, _invulnerabilityRemaining - dt);
    if (_invulnerabilityRemaining > 0) {
      return;
    }

    for (final projectile in _projectiles) {
      final dx = projectile.x - _soulX;
      final dy = projectile.y - _soulY;
      final collisionRadius = projectile.radius + soulRadius;
      if (dx * dx + dy * dy <= collisionRadius * collisionRadius) {
        _hitsTaken++;
        _invulnerabilityRemaining = invulnerabilitySeconds;
        return;
      }
    }
  }
}
