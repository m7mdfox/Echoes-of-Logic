import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../features/characters/domain/character_facing.dart';
import '../characters/character_animation_resources.dart';

/// Character actor for the opening cutscene.
///
/// It renders only existing character animation resources: directional body
/// animations via `bodyAnimation` and one-shot reactions via `reaction`. It
/// owns no images and has no procedural fallback.
class CutsceneCharacterComponent extends PositionComponent {
  CutsceneCharacterComponent({
    required this.resources,
    required Vector2 position,
    required Vector2 size,
    int priority = 10,
    this.isVisible = true,
  }) : super(
         position: position,
         size: size,
         anchor: Anchor.center,
         priority: priority,
       );

  /// Pre-loaded animation resources owned by the game, not this component.
  final CharacterAnimationResources resources;

  /// Whether the actor is drawn. The protagonist starts hidden inside the
  /// portal and becomes visible when emerging.
  bool isVisible;

  String? _currentKey;
  SpriteAnimation? _currentAnimation;
  SpriteAnimationTicker? _ticker;
  bool _isReaction = false;

  /// Currently selected animation key, for tests and diagnostics.
  String? get currentAnimationKey => _currentKey;

  /// Selects a looping directional body animation.
  void playBody(BodyAnimationState state, CharacterFacing facing) {
    final key = '${state.value}/${facing.value}';
    if (key == _currentKey) {
      return;
    }
    _setAnimation(
      key,
      resources.bodyAnimation(state, facing: facing),
      isReaction: false,
    );
  }

  /// Plays a one-shot reaction animation such as Turin's `charge`.
  void playReaction(String id) {
    final key = 'reaction/$id';
    if (key == _currentKey) {
      return;
    }
    _setAnimation(key, resources.reaction(id), isReaction: true);
  }

  void _setAnimation(
    String key,
    SpriteAnimation? animation, {
    required bool isReaction,
  }) {
    _currentKey = key;
    _currentAnimation = animation;
    _isReaction = isReaction;
    _ticker = animation?.createTicker();
  }

  @override
  void update(double dt) {
    super.update(dt);
    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    if (!isVisible) {
      return;
    }
    final animation = _currentAnimation;
    if (animation == null) {
      return;
    }
    final frame = _ticker?.currentFrame.sprite ?? animation.frames.first.sprite;
    final source = frame.srcSize;
    if (source.x <= 0 || source.y <= 0) {
      return;
    }
    // Body frames fit the actor box; reaction art keeps its native size so the
    // existing charge effect is not shrunk below its authored resolution.
    final scale = _isReaction
        ? 1.0
        : math.min(size.x / source.x, size.y / source.y);
    frame.render(
      canvas,
      position: Vector2(size.x / 2, size.y / 2),
      size: Vector2(source.x * scale, source.y * scale),
      anchor: Anchor.center,
    );
  }
}
