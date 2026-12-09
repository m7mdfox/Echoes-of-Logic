import 'dart:ui';

import 'package:flame/components.dart';

import '../../features/exploration/domain/world_enemy_placement.dart';
import '../../services/assets/enemy_art.dart';

class OverworldEnemyComponent extends PositionComponent {
  OverworldEnemyComponent({required this.placement, EnemyArt? art})
    : _art = art,
      super(
        position: Vector2(placement.position.x, placement.position.y),
        size: Vector2(placement.hitboxSize.width, placement.hitboxSize.height),
        anchor: Anchor.center,
        priority: 6,
      );

  static const int drawPriority = 6;

  static final Paint _shadow = Paint()..color = const Color(0x55000000);
  static final Paint _spritePaint = Paint()..filterQuality = FilterQuality.none;

  final WorldEnemyPlacement placement;

  EnemyArt? _art;

  EnemyArt? get art => _art;

  @override
  void onLoad() {
    super.onLoad();
    if (_art != null) {
      return;
    }
    sharedEnemyArt(placement.enemyId).then<void>((art) {
      _art = art;
      size = Vector2(art.sourceRect.width, art.sourceRect.height);
    }, onError: (Object _) {});
  }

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
