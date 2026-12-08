import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../features/characters/domain/character_facing.dart';
import '../characters/character_animation_resources.dart';
import '../collision/player_collision_resolver.dart';
import '../movement/companion_follow.dart';

/// Turin companion rendered from pre-loaded animation resources.
///
/// The component never owns a procedural fallback: it renders only when
/// resources are present and a valid animation has been selected. Resource
/// ownership follows the established contract (the game owns the aggregate and
/// disposes it).
class GuardianComponent extends PositionComponent {
  GuardianComponent({
    required this.resources,
    required Vector2 Function() readProtagonistPosition,
    required CharacterFacing Function() readProtagonistFacing,
    required PlayerCollisionResolver collisionResolver,
    Vector2? initialPosition,
    double followDistance = CompanionFollow.defaultFollowDistance,
    double followSpeed = CompanionFollow.defaultFollowSpeed,
    double stopDistance = CompanionFollow.defaultStopDistance,
    Vector2? collisionBodySize,
    Vector2? collisionBodyOffset,
  }) : _readProtagonistPosition = readProtagonistPosition,
       _readProtagonistFacing = readProtagonistFacing,
       _collisionResolver = collisionResolver,
       _followDistance = followDistance,
       _followSpeed = followSpeed,
       _stopDistance = stopDistance,
       _collisionBodySize = Vector2.copy(collisionBodySize ?? Vector2(32, 12)),
       _collisionBodyOffset = Vector2.copy(
         collisionBodyOffset ?? Vector2(0, 26),
       ),
       _facing = CharacterFacing.down,
       super(
         position: initialPosition ?? Vector2.zero(),
         size: Vector2(64, 64),
         anchor: Anchor.center,
         priority: 9,
       );

  /// Pre-loaded Turin animation resources. Non-null by contract.
  final CharacterAnimationResources resources;

  final Vector2 Function() _readProtagonistPosition;
  final CharacterFacing Function() _readProtagonistFacing;
  PlayerCollisionResolver _collisionResolver;
  final double _followDistance;
  final double _followSpeed;
  final double _stopDistance;
  final Vector2 _collisionBodySize;
  final Vector2 _collisionBodyOffset;

  CharacterFacing _facing;
  String? _currentKey;
  SpriteAnimation? _currentAnimation;
  SpriteAnimationTicker? _ticker;

  bool _initialized = false;

  /// Minimum applied displacement (world units) that counts as actual
  /// movement for animation purposes. Anything smaller is treated as
  /// floating-point noise or a fully blocked step, so Turin does not get
  /// stuck in his walking animation.
  static const double _movementEpsilon = 1e-3;

  /// Currently selected animation key, exposed for tests/diagnostics.
  String? get currentAnimationKey => _currentKey;

  /// Current facing direction, retained while stationary.
  CharacterFacing get currentFacing => _facing;

  /// Replaces the collision resolver after the active world changes.
  void updateCollisionResolver(PlayerCollisionResolver resolver) {
    _collisionResolver = resolver;
  }

  /// World-space collision body, positioned around Turin's feet.
  ///
  /// The sprite is rendered with a center anchor (consistent with the
  /// protagonist's coordinate convention), so the world position is the visual
  /// center. The feet sit at the bottom of the 64x64 canvas (about 32 units
  /// below the center); the body is placed there with a small clearance, like
  /// the protagonist's feet body.
  Rect get collisionBody {
    final centerX = position.x + _collisionBodyOffset.x;
    final centerY = position.y + _collisionBodyOffset.y;
    return Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: _collisionBodySize.x,
      height: _collisionBodySize.y,
    );
  }

  @override
  void update(double dt) {
    super.update(dt);

    final protagonistPosition = _readProtagonistPosition();
    final protagonistFacing = _readProtagonistFacing();
    final target = CompanionFollow.targetBehind(
      protagonistPosition,
      protagonistFacing,
      distance: _followDistance,
    );

    if (!_initialized) {
      position = target.clone();
      _initialized = true;
      _updateAnimation(Vector2.zero(), dt);
      return;
    }

    final desired = target - position;
    final distance = desired.length;

    Vector2 resolved = Vector2.zero();
    bool moved = false;
    if (distance > _stopDistance) {
      final step = CompanionFollow.smoothStep(desired, dt, speed: _followSpeed);
      resolved = _collisionResolver.resolve(body: collisionBody, delta: step);
      moved = resolved.length > _movementEpsilon;
      if (moved) {
        position.add(resolved);
      }
    }

    _updateAnimation(moved ? resolved : Vector2.zero(), dt);
  }

  void _updateAnimation(Vector2 movementDelta, double dt) {
    final bool moving = movementDelta.length > _movementEpsilon;
    CharacterFacing facing = _facing;
    if (moving) {
      if (movementDelta.x.abs() >= movementDelta.y.abs()) {
        facing = movementDelta.x >= 0
            ? CharacterFacing.right
            : CharacterFacing.left;
      } else {
        facing = movementDelta.y >= 0
            ? CharacterFacing.down
            : CharacterFacing.up;
      }
      _facing = facing;
    }

    final String key = moving ? 'walk/${facing.value}' : 'idle/${facing.value}';
    if (key != _currentKey) {
      _currentKey = key;
      _currentAnimation = moving
          ? resources.bodyAnimation(BodyAnimationState.walk, facing: facing)
          : resources.bodyAnimation(BodyAnimationState.idle, facing: facing);
      _ticker = _currentAnimation?.createTicker();
    }

    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final animation = _currentAnimation;
    final ticker = _ticker;
    if (animation != null) {
      final frame = ticker != null
          ? ticker.currentFrame.sprite
          : animation.frames.first.sprite;
      final srcSize = frame.srcSize;
      frame.render(
        canvas,
        position: Vector2(size.x / 2, size.y / 2),
        size: Vector2(srcSize.x, srcSize.y),
        anchor: Anchor.center,
      );
      return;
    }
    // No procedural fallback: render nothing when no animation is available.
  }
}
