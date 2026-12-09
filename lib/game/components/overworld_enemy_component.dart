import 'dart:ui';

import 'package:flame/components.dart';

import '../../features/exploration/domain/world_enemy_placement.dart';
import '../../services/assets/enemy_art.dart';

/// Overworld representation of one authored enemy placement.
///
/// The component draws the encounter's real sprite once its art is available,
/// bottom-anchored inside the placement's hitbox so the mark the player walks
/// into is the enemy they fight. Multi-pose sheets (the Axiom Warden) show pose
/// 0; single-frame art (the Watercooler) shows its only frame. Until the shared
/// sprite finishes decoding it draws only the ground shadow, so nothing is
/// invented and no stale placeholder art is shown.
///
/// The component owns no behaviour beyond its presentation: contact is detected
/// by the engine from [hitboxRect], and the battle itself lives in the
/// application layer.
class OverworldEnemyComponent extends PositionComponent {
  OverworldEnemyComponent({required this.placement, EnemyArt? art})
    : _art = art,
      super(
        position: Vector2(placement.position.x, placement.position.y),
        size: Vector2(placement.hitboxSize.width, placement.hitboxSize.height),
        anchor: Anchor.center,
        priority: 6,
      );

  /// Draw order of an overworld enemy: above the map and solids, below NPCs,
  /// Turin and the player.
  static const int drawPriority = 6;

  static final Paint _shadow = Paint()..color = const Color(0x55000000);
  static final Paint _spritePaint = Paint()..filterQuality = FilterQuality.none;

  /// The authored placement this component stands for.
  final WorldEnemyPlacement placement;

  EnemyArt? _art;

  /// The art currently drawn, once decoded.
  EnemyArt? get art => _art;

  @override
  void onLoad() {
    super.onLoad();
    if (_art != null) {
      return;
    }
    // Fire and forget: the overworld never waits for a small enemy sprite, and
    // a failure simply leaves the shadow mark in place.
    sharedEnemyArt(placement.enemyId).then<void>((art) {
      if (!isMounted) {
        art.dispose();
        return;
      }
      _art = art;
    }, onError: (Object _) {});
  }

  /// Contact area in world coordinates, derived from [placement].
  Rect get hitboxRect => placement.hitboxRect;

  @override
  void render(Canvas canvas) {
    canvas.drawOval(
      Rect.fromLTWH(size.x * 0.12, size.y - 3, size.x * 0.76, 4),
      _shadow,
    );

    final art = _art;
    if (art == null) {
      return;
    }
    // Overworld art is authored at world resolution, so it is drawn 1:1 and
    // only centred horizontally: scaling it would blur the pixel grid. The
    // Warden sheet's first pose is exactly the idle mark the player approaches.
    final source = art.sourceRect;
    final left = (size.x - source.width) / 2;
    canvas.drawImageRect(
      art.image,
      source,
      Rect.fromLTWH(left, size.y - source.height, source.width, source.height),
      _spritePaint,
    );
  }
}
