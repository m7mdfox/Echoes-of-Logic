import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';

import '../../core/events/game_event.dart';
import '../../core/events/game_event_bus.dart';
import '../../features/combat/domain/dodge_simulation.dart';
import '../input/virtual_joystick.dart';
import 'dodge_box_component.dart';
import 'projectile_component.dart';
import 'soul_component.dart';

/// Flame host for the deterministic dodge-box simulation.
///
/// The game owns rendering and frame timing only. Damage, turns, victory and
/// defeat stay in `CombatEngine`; this arena reports a finite run through
/// [DodgeCompleted].
class DodgeArenaGame extends FlameGame {
  DodgeArenaGame({required this.simulation, required this.eventBus});

  final DodgeSimulation simulation;
  final GameEventBus eventBus;

  late final VirtualJoystick _joystick;
  late final SoulComponent _soul;
  final Map<int, ProjectileComponent> _projectiles =
      <int, ProjectileComponent>{};
  bool _completionEmitted = false;

  VirtualJoystick get joystick => _joystick;

  @override
  Color backgroundColor() => const Color(0xFF07090C);

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.position = Vector2.zero();
    await world.add(
      DodgeBoxComponent(
        width: simulation.boxWidth,
        height: simulation.boxHeight,
      ),
    );
    _soul = SoulComponent(radius: simulation.soulRadius);
    await world.add(_soul);
    _joystick = VirtualJoystick();
    await camera.viewport.add(_joystick);
    _syncView();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!isLoaded) {
      return;
    }
    if (simulation.isFinished) {
      _emitCompletion();
      return;
    }

    simulation.step(
      dt,
      inputX: _joystick.relativeDelta.x,
      inputY: _joystick.relativeDelta.y,
    );
    _syncView();

    if (simulation.isFinished) {
      _emitCompletion();
    }
  }

  void _emitCompletion() {
    if (_completionEmitted) {
      return;
    }
    _completionEmitted = true;
    eventBus.emit(
      DodgeCompleted(
        hitsTaken: simulation.hitsTaken,
        durationSeconds: simulation.elapsedSeconds,
      ),
    );
  }

  void _syncView() {
    _soul.sync(
      x: simulation.soulX,
      y: simulation.soulY,
      blinking: simulation.invulnerabilityRemaining > 0,
    );

    final activeIds = <int>{};
    for (final projectile in simulation.activeProjectiles) {
      activeIds.add(projectile.id);
      final component = _projectiles[projectile.id];
      if (component == null) {
        final created = ProjectileComponent(
          projectileId: projectile.id,
          radius: projectile.radius,
        );
        created.sync(x: projectile.x, y: projectile.y);
        _projectiles[projectile.id] = created;
        world.add(created);
      } else {
        component.sync(x: projectile.x, y: projectile.y);
      }
    }

    final staleIds = _projectiles.keys
        .where((id) => !activeIds.contains(id))
        .toList(growable: false);
    for (final id in staleIds) {
      _projectiles.remove(id)?.removeFromParent();
    }
  }
}
