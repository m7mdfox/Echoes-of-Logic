import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../features/characters/domain/character_facing.dart';
import '../characters/character_animation_resources.dart';
import '../collision/player_collision_resolver.dart';
import '../movement/player_movement.dart';

/// Temporary player actor with placeholder pixel-art graphics.
///
/// This component owns its transform and drawing only. Movement maths lives in
/// [PlayerMovement], collision resolution is injected as
/// [PlayerCollisionResolver], and input is supplied by the game through a
/// callback so the component never depends on the joystick or Flutter widgets.
/// The starting position is supplied by the game from the validated world
/// definition spawn; the component has no implicit default.
class PlayerComponent extends PositionComponent {
  PlayerComponent({
    required PlayerMovement movement,
    required Vector2 Function() readInput,
    required PlayerCollisionResolver collisionResolver,
    required Vector2 position,
    this.characterResources,
    Vector2? collisionBodySize,
    Vector2? collisionBodyOffset,
  }) : _movement = movement,
       _readInput = readInput,
       _collisionResolver = collisionResolver,
       _collisionBodySize = Vector2.copy(
         collisionBodySize ?? defaultCollisionBodySize,
       ),
       _collisionBodyOffset = Vector2.copy(
         collisionBodyOffset ?? defaultCollisionBodyOffset,
       ),
       _facing = CharacterFacing.down,
       super(
         position: position,
         size: Vector2(30, 42),
         anchor: Anchor.center,
         priority: 10,
       );

  /// Feet-sized collision body, deliberately independent of the visual size.
  static Vector2 get defaultCollisionBodySize => Vector2(18, 12);

  /// Offset from the visual center to the collision body center.
  static Vector2 get defaultCollisionBodyOffset => Vector2(0, 15);

  final PlayerMovement _movement;
  final Vector2 Function() _readInput;
  PlayerCollisionResolver _collisionResolver;
  final Vector2 _collisionBodySize;
  final Vector2 _collisionBodyOffset;

  /// Optional protagonist animation resources. When null, the procedural
  /// placeholder rendering is used.
  final CharacterAnimationResources? characterResources;

  /// Currently selected animation key (`walk/<facing>` or `idle/<facing>`),
  /// exposed for tests and diagnostics.
  String? get currentAnimationKey => _currentKey;

  /// Current facing direction, retained while idle or blocked.
  CharacterFacing get currentFacing => _facing;

  CharacterFacing _facing;
  String? _currentKey;
  SpriteAnimation? _currentAnimation;
  SpriteAnimationTicker? _ticker;

  static const Color _cloakColor = Color(0xFF2C5F9E);
  static const Color _cloakOutline = Color(0xFF12283F);
  static const Color _hoodColor = Color(0xFF1B3A5C);
  static const Color _skinColor = Color(0xFFE0C6A8);
  static const Color _beltColor = Color(0xFF6B4A2F);
  static const Color _deviceColor = Color(0xFFC9A227);

  final Paint _shadowPaint = Paint()..color = const Color(0x55000000);
  final Paint _cloakPaint = Paint()..color = _cloakColor;
  final Paint _cloakOutlinePaint = Paint()
    ..color = _cloakOutline
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;
  final Paint _hoodPaint = Paint()..color = _hoodColor;
  final Paint _skinPaint = Paint()..color = _skinColor;
  final Paint _eyePaint = Paint()..color = const Color(0xFF101820);
  final Paint _beltPaint = Paint()..color = _beltColor;
  final Paint _devicePaint = Paint()..color = _deviceColor;

  /// Sets the facing used to select the idle/walk animation.
  ///
  /// Used when a scene transition places the player with a fixed direction;
  /// the next update selects the matching animation without changing the
  /// character itself.
  void face(CharacterFacing facing) {
    if (_facing == facing) {
      return;
    }
    _facing = facing;
    _currentKey = null;
  }

  /// Replaces the collision resolver after the active world changes.
  void updateCollisionResolver(PlayerCollisionResolver resolver) {
    _collisionResolver = resolver;
  }

  /// Current world-space collision body, positioned around the feet.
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
    final desiredDelta = _movement.deltaFor(_readInput(), dt);

    final resolvedDelta = desiredDelta.isZero()
        ? Vector2.zero()
        : _collisionResolver.resolve(body: collisionBody, delta: desiredDelta);
    if (!resolvedDelta.isZero()) {
      position.add(resolvedDelta);
    }

    if (characterResources != null) {
      _updateAnimation(resolvedDelta, dt);
    }
  }

  void _updateAnimation(Vector2 movementDelta, double dt) {
    final resources = characterResources!;
    final bool walking = !movementDelta.isZero();
    CharacterFacing facing = _facing;
    if (walking) {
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

    final String key = walking
        ? 'walk/${facing.value}'
        : 'idle/${facing.value}';
    if (key != _currentKey) {
      _currentKey = key;
      if (walking) {
        _currentAnimation = resources.bodyAnimation(
          BodyAnimationState.walk,
          facing: facing,
        );
      } else {
        _currentAnimation = resources.bodyAnimation(
          BodyAnimationState.idle,
          facing: facing,
        );
      }
      _ticker = _currentAnimation?.createTicker();
    }

    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final animation = _currentAnimation;
    final ticker = _ticker;
    if (characterResources != null && animation != null) {
      final frame = ticker != null
          ? ticker.currentFrame.sprite
          : animation.frames.first.sprite;
      final srcSize = frame.srcSize;
      const scale = 42.0 / 38.0;
      frame.render(
        canvas,
        position: Vector2(15, 21),
        size: Vector2(srcSize.x * scale, srcSize.y * scale),
        anchor: Anchor.center,
      );
      return;
    }

    canvas.drawOval(const Rect.fromLTWH(4, 34, 22, 7), _shadowPaint);

    final cloak = Path()
      ..moveTo(15, 12)
      ..lineTo(27, 24)
      ..lineTo(24, 40)
      ..lineTo(6, 40)
      ..lineTo(3, 24)
      ..close();
    canvas.drawPath(cloak, _cloakPaint);
    canvas.drawPath(cloak, _cloakOutlinePaint);

    canvas.drawRect(const Rect.fromLTWH(6, 28, 18, 3), _beltPaint);
    canvas.drawRect(const Rect.fromLTWH(23, 24, 4, 5), _devicePaint);

    canvas.drawCircle(const Offset(15, 10), 8, _hoodPaint);
    canvas.drawCircle(const Offset(15, 11), 5.5, _skinPaint);
    canvas.drawRect(const Rect.fromLTWH(12, 10, 1.5, 2), _eyePaint);
    canvas.drawRect(const Rect.fromLTWH(16.5, 10, 1.5, 2), _eyePaint);
  }
}
