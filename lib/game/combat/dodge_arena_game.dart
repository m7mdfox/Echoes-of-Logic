import 'dart:async';
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart' show ValueListenable;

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
///
/// The arena can fill the whole battle screen while the box is drawn at one
/// specific place: [updateViewport] sets the world-to-pixel [viewZoom] and the
/// logical screen position of the box centre, so the rendered box always equals
/// the simulation's collision rectangle.
class DodgeArenaGame extends FlameGame {
  DodgeArenaGame({
    required this.simulation,
    required this.eventBus,
    this.analogInput,
    double viewZoom = 1,
    Offset? arenaCenter,
  }) : _viewZoom = viewZoom,
       _arenaCenter = arenaCenter;

  final DodgeSimulation simulation;
  final GameEventBus eventBus;

  /// Optional external analog input (the battle HUD's movement pad).
  ///
  /// When supplied, the arena reads it instead of its own touch joystick, so the
  /// control can live outside the box without touching the simulation.
  final ValueListenable<Offset>? analogInput;

  double _viewZoom;
  Offset? _arenaCenter;
  bool _hasLayout = false;

  late final VirtualJoystick _joystick;
  late final SoulComponent _soul;
  final Map<int, ProjectileComponent> _projectiles =
      <int, ProjectileComponent>{};
  bool _completionEmitted = false;

  /// The built-in touch joystick. Only mounted when no [analogInput] is given.
  VirtualJoystick get joystick => _joystick;

  /// Current world-units-to-logical-pixels factor.
  double get viewZoom => _viewZoom;

  /// Logical position of the box centre inside the game's viewport.
  Offset get arenaCenter => _arenaCenter ?? Offset(size.x / 2, size.y / 2);

  /// The arena is transparent so the battle stage's animated grid shows through
  /// it; the box frame is drawn by [DodgeBoxComponent].
  @override
  Color backgroundColor() => const Color(0x00000000);

  /// Places the box at [center] (logical pixels from the top-left of the game)
  /// scaled by [zoom].
  void updateViewport({required double zoom, required Offset center}) {
    if (zoom == _viewZoom && center == _arenaCenter) {
      return;
    }
    _viewZoom = zoom;
    _arenaCenter = center;
    _applyCamera();
  }

  void _applyCamera() {
    // Flame asserts on `size` until the game has been laid out, and the battle
    // screen asks for the mapping during the first build, before mount.
    if (!_hasLayout) {
      return;
    }
    if (size.x <= 0 || size.y <= 0 || _viewZoom <= 0) {
      return;
    }
    final target = arenaCenter;
    camera.viewfinder.zoom = _viewZoom;
    camera.viewfinder.position.setValues(
      (size.x / 2 - target.dx) / _viewZoom,
      (size.y / 2 - target.dy) / _viewZoom,
    );
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _hasLayout = true;
    _applyCamera();
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    camera.viewfinder.anchor = Anchor.center;
    _joystick = VirtualJoystick();
    if (analogInput == null) {
      await camera.viewport.add(_joystick);
    }
    _applyCamera();
    await world.add(
      DodgeBoxComponent(
        width: simulation.boxWidth,
        height: simulation.boxHeight,
      ),
    );
    _soul = SoulComponent(radius: simulation.soulRadius);
    await world.add(_soul);
    _syncView();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _hasLayout = true;
    _applyCamera();
    if (!isLoaded) {
      return;
    }
    if (simulation.isFinished) {
      _emitCompletion();
      return;
    }

    final input = analogInput?.value;
    simulation.step(
      dt,
      inputX: input?.dx ?? _joystick.relativeDelta.x,
      inputY: input?.dy ?? _joystick.relativeDelta.y,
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
