import 'dart:ui';

import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart'
    as domain;
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_solid_area.dart';
import 'package:echoes_of_logic/game/world/world_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final definition = WorldDefinition(
    id: 'conversion-world',
    bounds: domain.WorldBounds.centered(width: 600, height: 300),
    spawnPoint: const WorldPoint(x: 40, y: -30),
    solidAreas: <WorldSolidArea>[
      WorldSolidArea(left: -120, top: -20, width: 40, height: 80),
      WorldSolidArea(left: 100, top: 50, width: 60, height: 40),
    ],
  );

  test('converts definition bounds to the engine world rectangle', () {
    final bounds = toGameWorldBounds(definition);

    expect(bounds.left, closeTo(-300, 1e-9));
    expect(bounds.top, closeTo(-150, 1e-9));
    expect(bounds.right, closeTo(300, 1e-9));
    expect(bounds.bottom, closeTo(150, 1e-9));
    expect(bounds.width, closeTo(600, 1e-9));
    expect(bounds.height, closeTo(300, 1e-9));
  });

  test('converts solid areas to engine rectangles in definition order', () {
    final rects = toSolidObstacleRects(definition);

    expect(rects, <Rect>[
      const Rect.fromLTWH(-120, -20, 40, 80),
      const Rect.fromLTWH(100, 50, 60, 40),
    ]);
  });

  test('returns an unmodifiable engine solid collection', () {
    final rects = toSolidObstacleRects(definition);

    expect(() => rects.add(Rect.zero), throwsUnsupportedError);
  });

  test('keeps both adapters derived from the same definition', () {
    final bounds = toGameWorldBounds(definition);
    final rects = toSolidObstacleRects(definition);

    expect(bounds.left, closeTo(definition.bounds.left, 1e-9));
    expect(bounds.top, closeTo(definition.bounds.top, 1e-9));
    expect(bounds.right, closeTo(definition.bounds.right, 1e-9));
    expect(bounds.bottom, closeTo(definition.bounds.bottom, 1e-9));
    for (final area in rects) {
      expect(area.left, greaterThanOrEqualTo(definition.bounds.left));
      expect(area.right, lessThanOrEqualTo(definition.bounds.right));
      expect(area.top, greaterThanOrEqualTo(definition.bounds.top));
      expect(area.bottom, lessThanOrEqualTo(definition.bounds.bottom));
    }
  });
}
