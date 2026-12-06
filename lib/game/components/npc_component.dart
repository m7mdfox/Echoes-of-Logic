import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import '../../features/characters/domain/body_animation_state.dart';
import '../../features/characters/domain/character_facing.dart';
import '../../features/exploration/domain/world_npc_facing.dart';
import '../characters/character_animation_resources.dart';

/// Stationary NPC rendered from pre-loaded directional idle resources.
///
/// The component is presentation and animation only: collision is authored as
/// ordinary world solid areas, and the component never owns its resources. The
/// game owns the aggregate and disposes it after removing the component.
///
/// A single scale is derived from the canonical `idle/down` frame so a
/// character whose facing frames have slightly different heights keeps a
/// stable on-screen size as it turns.
class NpcComponent extends PositionComponent {
  NpcComponent({
    required this.resources,
    required WorldNpcFacing facing,
    required double displayHeight,
    required Vector2 position,
  }) : _facing = _toCharacterFacing(facing),
       super(
         position: position,
         size: Vector2.all(displayHeight),
         anchor: Anchor.center,
         priority: 8,
       ) {
    final downAnimation = resources.bodyAnimation(
      BodyAnimationState.idle,
      facing: CharacterFacing.down,
    );
    final downFrames = downAnimation?.frames;
    if (downFrames == null || downFrames.isEmpty) {
      throw StateError(
        'NPC ${resources.animationSet.characterId} has no idle/down frame.',
      );
    }
    final baseHeight = downFrames.first.sprite.srcSize.y;
    if (baseHeight <= 0) {
      throw StateError(
        'NPC ${resources.animationSet.characterId} has an invalid idle/down '
        'frame height.',
      );
    }
    _displayScale = displayHeight / baseHeight;

    final animation = resources.bodyAnimation(
      BodyAnimationState.idle,
      facing: _facing,
    );
    if (animation == null) {
      throw StateError(
        'NPC ${resources.animationSet.characterId} has no idle '
        '${_facing.value} animation.',
      );
    }
    _ticker = animation.createTicker();
  }

  /// Pre-loaded, non-owned animation resources.
  final CharacterAnimationResources resources;

  final CharacterFacing _facing;
  late final double _displayScale;
  SpriteAnimationTicker? _ticker;

  /// Currently selected animation key, exposed for tests/diagnostics.
  String get currentAnimationKey => 'idle/${_facing.value}';

  /// Scale applied to the source frames, exposed for tests/diagnostics.
  double get displayScale => _displayScale;

  @override
  void update(double dt) {
    super.update(dt);
    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final frame = _ticker?.currentFrame.sprite;
    if (frame == null) {
      return;
    }
    final srcSize = frame.srcSize;
    frame.render(
      canvas,
      position: Vector2(size.x / 2, size.y / 2),
      size: Vector2(srcSize.x * _displayScale, srcSize.y * _displayScale),
      anchor: Anchor.center,
    );
  }

  static CharacterFacing _toCharacterFacing(WorldNpcFacing facing) =>
      switch (facing) {
        WorldNpcFacing.down => CharacterFacing.down,
        WorldNpcFacing.left => CharacterFacing.left,
        WorldNpcFacing.right => CharacterFacing.right,
        WorldNpcFacing.up => CharacterFacing.up,
      };
}
