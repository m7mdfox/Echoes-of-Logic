import 'dart:io';

import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

const WorldDefinitionJsonCodec _codec = WorldDefinitionJsonCodec();

// The player collision body is 18 x 12 centred (0, 15) on the position.
const double _bodyHalfWidth = 9;
const double _bodyTopOffset = 9;
const double _bodyBottomOffset = 21;

WorldDefinition _region(String regionId) =>
    _codec.decode(File(pathmereRegionAssetPaths[regionId]!).readAsStringSync());

/// Whether the player body at [position] fits inside the bounds and clears
/// every solid.
bool _bodyIsFreeIn(WorldDefinition definition, WorldPoint position) {
  final left = position.x - _bodyHalfWidth;
  final right = position.x + _bodyHalfWidth;
  final top = position.y + _bodyTopOffset;
  final bottom = position.y + _bodyBottomOffset;
  if (left < definition.bounds.left ||
      right > definition.bounds.right ||
      top < definition.bounds.top ||
      bottom > definition.bounds.bottom) {
    return false;
  }
  for (final solid in definition.solidAreas) {
    if (right > solid.left &&
        left < solid.right &&
        bottom > solid.top &&
        top < solid.bottom) {
      return false;
    }
  }
  return true;
}

/// Flood fills the walkable ground from the spawn and returns a reachability
/// test for body positions.
bool Function(WorldPoint) _reachability(
  WorldDefinition definition, {
  double step = 2,
}) {
  final minX = definition.bounds.left;
  final minY = definition.bounds.top;
  final cols = (definition.bounds.width / step).round();
  final rows = (definition.bounds.height / step).round();
  int index(int cx, int cy) => cy * (cols + 1) + cx;

  final free = List<bool>.filled((cols + 1) * (rows + 1), false);
  for (var cy = 0; cy <= rows; cy++) {
    for (var cx = 0; cx <= cols; cx++) {
      free[index(cx, cy)] = _bodyIsFreeIn(
        definition,
        WorldPoint(x: minX + cx * step, y: minY + cy * step),
      );
    }
  }

  final start = index(
    ((definition.spawnPoint.x - minX) / step).round(),
    ((definition.spawnPoint.y - minY) / step).round(),
  );
  final seen = List<bool>.filled(free.length, false);
  if (free[start]) {
    seen[start] = true;
    final queue = <int>[start];
    for (var head = 0; head < queue.length; head++) {
      final current = queue[head];
      final cx = current % (cols + 1);
      final cy = current ~/ (cols + 1);
      for (final (dx, dy) in <(int, int)>[(1, 0), (-1, 0), (0, 1), (0, -1)]) {
        final nx = cx + dx;
        final ny = cy + dy;
        if (nx < 0 || ny < 0 || nx > cols || ny > rows) {
          continue;
        }
        final next = index(nx, ny);
        if (!seen[next] && free[next]) {
          seen[next] = true;
          queue.add(next);
        }
      }
    }
  }

  return (WorldPoint point) {
    final cx = ((point.x - minX) / step).round();
    final cy = ((point.y - minY) / step).round();
    if (cx < 0 || cy < 0 || cx > cols || cy > rows) {
      return false;
    }
    return seen[index(cx, cy)];
  };
}

bool _overlapsAnySolid(WorldDefinition definition, WorldInteractionZone zone) =>
    definition.solidAreas.any(
      (solid) =>
          zone.bounds.left < solid.right &&
          zone.bounds.right > solid.left &&
          zone.bounds.top < solid.bottom &&
          zone.bounds.bottom > solid.top,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const expected = <String, (String, double, double)>{
    'pathmere_bakery': ('Pathmere Bakery', 310, 226),
    'pathmere_cafe': ('Pathmere Café', 317, 237),
    'pathmere_sans_shop': ("Sans's Shop", 455, 236),
  };

  test('interiors expose their player-facing region names', () {
    // The HUD pill reads these strings after a door transition, so they are
    // asserted directly rather than only through the per-region group.
    expect(_region('pathmere_bakery').displayName, 'Pathmere Bakery');
    expect(_region('pathmere_cafe').displayName, 'Pathmere Café');
    expect(_region('pathmere_sans_shop').displayName, "Sans's Shop");
  });

  for (final entry in expected.entries) {
    final regionId = entry.key;
    final (displayName, width, height) = entry.value;

    group('$regionId interior', () {
      late final WorldDefinition interior;
      late final WorldDefinition village;

      setUpAll(() {
        interior = _region(regionId);
        village = _region('pathmere_village_1');
      });

      test('authors its bounds, display name and map art', () {
        expect(interior.id, regionId);
        expect(interior.displayName, displayName);
        expect(interior.bounds.width, closeTo(width, 1e-9));
        expect(interior.bounds.height, closeTo(height, 1e-9));
        expect(interior.backgroundImageAsset, isNotNull);
        expect(interior.npcPlacements, isEmpty);
        expect(interior.solidAreas, isNotEmpty);
      });

      test('spawns the player body clear of every solid', () {
        expect(
          _bodyIsFreeIn(interior, interior.spawnPoint),
          isTrue,
          reason: 'spawn body is blocked',
        );
      });

      test(
        'keeps its exit zone inside the bounds and clear of every solid',
        () {
          final exit = interior.interactionZones.single;

          expect(exit.isSceneTransition, isTrue);
          expect(exit.dialogueId, isNull);
          expect(exit.promptLabel, 'Exit');
          expect(exit.bounds.left, greaterThanOrEqualTo(interior.bounds.left));
          expect(exit.bounds.top, greaterThanOrEqualTo(interior.bounds.top));
          expect(exit.bounds.right, lessThanOrEqualTo(interior.bounds.right));
          expect(exit.bounds.bottom, lessThanOrEqualTo(interior.bounds.bottom));
          expect(_overlapsAnySolid(interior, exit), isFalse);
        },
      );

      test('returns to the village doorway that enters it', () {
        final exit = interior.interactionZones.single;
        expect(exit.targetRegionId, 'pathmere_village_1');

        final entry = exit.targetEntryPoint!;
        expect(village.bounds.contains(entry), isTrue);
        expect(
          _bodyIsFreeIn(village, entry),
          isTrue,
          reason: 'return doorway body is blocked',
        );

        final door = village.interactionZones.singleWhere(
          (zone) => zone.targetRegionId == regionId,
        );
        expect(door.targetEntryPoint, interior.spawnPoint);
      });

      test('reaches the exit mat from the spawn', () {
        final reachable = _reachability(interior);
        final exit = interior.interactionZones.single;
        final mat = WorldPoint(
          x: (exit.bounds.left + exit.bounds.right) / 2,
          y: (exit.bounds.top + exit.bounds.bottom) / 2,
        );

        expect(
          reachable(mat),
          isTrue,
          reason: 'exit mat at ${mat.x},${mat.y} is unreachable',
        );
      });
    });
  }
}
