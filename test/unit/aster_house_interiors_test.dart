import 'dart:io';

import 'package:echoes_of_logic/data/repositories/asset_world_definition_repository.dart';
import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

const WorldDefinitionJsonCodec _codec = WorldDefinitionJsonCodec();

// The player collision body is 18 x 12 centred (0, 15) on the position.
const double _bodyHalfWidth = 9;
const double _bodyTopOffset = 9;
const double _bodyBottomOffset = 21;

WorldDefinition _region(String regionId) =>
    _codec.decode(File(pathmereRegionAssetPaths[regionId]!).readAsStringSync());

WorldPoint _bodyCentre(WorldPoint position) =>
    WorldPoint(x: position.x, y: position.y + 15);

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

bool _overlapsAnySolid(WorldDefinition definition, WorldInteractionZone zone) =>
    definition.solidAreas.any(
      (solid) =>
          zone.bounds.left < solid.right &&
          zone.bounds.right > solid.left &&
          zone.bounds.top < solid.bottom &&
          zone.bounds.bottom > solid.top,
    );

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

bool _blocks(WorldDefinition definition, double x, double y) =>
    definition.solidAreas.any(
      (solid) =>
          x >= solid.left &&
          x < solid.right &&
          y >= solid.top &&
          y < solid.bottom,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group("Aster's house interior", () {
    late final WorldDefinition house;
    late final WorldDefinition village;

    setUpAll(() {
      house = _region('pathmere_aster_house');
      village = _region('pathmere_village_1');
    });

    WorldInteractionZone zone(String id) =>
        house.interactionZones.firstWhere((zone) => zone.id == id);

    test('authors the interior, its art and its two scene zones', () {
      expect(house.id, 'pathmere_aster_house');
      expect(house.displayName, "Aster's House");
      expect(house.bounds.width, closeTo(316, 1e-9));
      expect(house.bounds.height, closeTo(235, 1e-9));
      expect(
        house.backgroundImageAsset,
        'assets/maps/interiors/aster_house.png',
      );
      expect(house.npcPlacements, isEmpty);
      expect(house.solidAreas, isNotEmpty);
      expect(house.interactionZones.map((zone) => zone.id), <String>[
        'aster_house_exit',
        'aster_bedroom_door',
      ]);
      for (final zone in house.interactionZones) {
        expect(zone.isSceneTransition, isTrue, reason: zone.id);
        expect(zone.dialogueId, isNull, reason: zone.id);
      }
    });

    test('spawns in the front doorway, clear of every solid', () {
      expect(_bodyIsFreeIn(house, house.spawnPoint), isTrue);

      // The arrival position already stands on the exit mat, so the way out is
      // offered without moving.
      final exit = zone('aster_house_exit');
      expect(exit.contains(_bodyCentre(house.spawnPoint)), isTrue);
      expect(exit.promptLabel, 'Exit');
    });

    test('the sticker door zone is walkable and clear of every solid', () {
      final door = zone('aster_bedroom_door');

      expect(door.promptLabel, 'Enter');
      expect(door.targetRegionId, 'pathmere_aster_room');
      expect(door.facing, WorldNpcFacing.up);
      expect(door.bounds.left, greaterThanOrEqualTo(house.bounds.left));
      expect(door.bounds.top, greaterThanOrEqualTo(house.bounds.top));
      expect(door.bounds.right, lessThanOrEqualTo(house.bounds.right));
      expect(door.bounds.bottom, lessThanOrEqualTo(house.bounds.bottom));
      expect(_overlapsAnySolid(house, door), isFalse);

      final exit = zone('aster_house_exit');
      expect(_overlapsAnySolid(house, exit), isFalse);
    });

    test('blocks the walls, the TV cabinet and the sofa', () {
      // Perimeter and the top wall the sticker door is set into.
      expect(_blocks(house, 0, -100), isTrue);
      expect(_blocks(house, -150, 0), isTrue);
      expect(_blocks(house, 152, 0), isTrue);
      expect(_blocks(house, -100, 110), isTrue);
      expect(_blocks(house, 140, 110), isTrue);

      // Middle wall/cabinet, its TV stand and the sofa.
      expect(_blocks(house, 0, -4), isTrue);
      expect(_blocks(house, 0, 25), isTrue);
      expect(_blocks(house, -16, 78), isTrue);

      // The rug corridor in front of the doors, the stairs and the floor.
      expect(_blocks(house, -10, -46), isFalse);
      expect(_blocks(house, -110, 20), isFalse);
      expect(_blocks(house, 0, 40), isFalse);
      expect(_blocks(house, 82, 84), isFalse);
    });

    test('reaches the sticker door and the exit mat from the spawn', () {
      final reachable = _reachability(house);

      expect(
        reachable(const WorldPoint(x: -10, y: -55)),
        isTrue,
        reason: 'sticker door mat is unreachable',
      );
      expect(
        reachable(const WorldPoint(x: 82, y: 70)),
        isTrue,
        reason: 'exit mat is unreachable',
      );
    });

    test('returns to the village doorway that enters it', () {
      final exit = zone('aster_house_exit');
      expect(exit.targetRegionId, 'pathmere_village_1');

      final entry = exit.targetEntryPoint!;
      expect(village.bounds.contains(entry), isTrue);
      expect(
        _bodyIsFreeIn(village, entry),
        isTrue,
        reason: 'return doorway body is blocked',
      );

      final door = village.interactionZones.singleWhere(
        (zone) => zone.id == 'aster_house_door',
      );
      expect(door.targetEntryPoint, house.spawnPoint);
      expect(door.targetRegionId, 'pathmere_aster_house');
      expect(door.facing, WorldNpcFacing.up);
      // Standing on the returned doorway offers the way back in.
      expect(door.contains(_bodyCentre(entry)), isTrue);
    });

    test('the sticker door leads to the bedroom entrance', () {
      final door = zone('aster_bedroom_door');
      final bedroom = _region('pathmere_aster_room');

      expect(door.targetEntryPoint, bedroom.spawnPoint);
      expect(
        _bodyIsFreeIn(bedroom, door.targetEntryPoint!),
        isTrue,
        reason: 'bedroom entrance body is blocked',
      );
    });
  });

  group("Aster's bedroom", () {
    late final WorldDefinition bedroom;
    late final WorldDefinition house;

    setUpAll(() {
      bedroom = _region('pathmere_aster_room');
      house = _region('pathmere_aster_house');
    });

    WorldInteractionZone exit() => bedroom.interactionZones.single;

    test('is a separate interior with its own art and exit', () {
      expect(bedroom.id, 'pathmere_aster_room');
      expect(bedroom.displayName, "Aster's Bedroom");
      expect(bedroom.bounds.width, closeTo(315, 1e-9));
      expect(bedroom.bounds.height, closeTo(237, 1e-9));
      expect(
        bedroom.backgroundImageAsset,
        'assets/maps/interiors/aster_room.png',
      );
      expect(bedroom.id, isNot(house.id));
      expect(bedroom.npcPlacements, isEmpty);

      expect(exit().id, 'aster_bedroom_exit');
      expect(exit().isSceneTransition, isTrue);
      expect(exit().dialogueId, isNull);
      expect(exit().promptLabel, 'Exit');
      expect(_overlapsAnySolid(bedroom, exit()), isFalse);
    });

    test('spawns in the doorway, clear of every solid', () {
      expect(_bodyIsFreeIn(bedroom, bedroom.spawnPoint), isTrue);
      expect(exit().contains(_bodyCentre(bedroom.spawnPoint)), isTrue);
    });

    test('blocks the desks, wardrobe, plant and bin', () {
      // Perimeter and the wall under the sticker garland.
      expect(_blocks(bedroom, 0, -100), isTrue);
      expect(_blocks(bedroom, -150, 0), isTrue);
      expect(_blocks(bedroom, 150, 0), isTrue);
      expect(_blocks(bedroom, -100, 100), isTrue);
      expect(_blocks(bedroom, 100, 100), isTrue);

      // The workstation cluster, wardrobe, plant and waste bin.
      expect(_blocks(bedroom, 0, 0), isTrue);
      expect(_blocks(bedroom, 100, -40), isTrue);
      expect(_blocks(bedroom, -105, 70), isTrue);
      expect(_blocks(bedroom, 110, 65), isTrue);

      // Floor in front of the desks and the doorway.
      expect(_blocks(bedroom, 0, -45), isFalse);
      expect(_blocks(bedroom, -50, 70), isFalse);
      expect(_blocks(bedroom, -1, 61), isFalse);
    });

    test('reaches the exit mat from the entrance', () {
      final reachable = _reachability(bedroom);

      expect(
        reachable(const WorldPoint(x: -1, y: 72)),
        isTrue,
        reason: 'exit mat is unreachable',
      );
    });

    test('returns into the house in front of the sticker door', () {
      expect(exit().targetRegionId, 'pathmere_aster_house');

      final entry = exit().targetEntryPoint!;
      expect(house.bounds.contains(entry), isTrue);
      expect(
        _bodyIsFreeIn(house, entry),
        isTrue,
        reason: 'return body is blocked in the house',
      );

      // The return position is inside the sticker-door zone, so the player is
      // offered the way back in rather than being transitioned automatically.
      final door = house.interactionZones.singleWhere(
        (zone) => zone.id == 'aster_bedroom_door',
      );
      expect(door.contains(_bodyCentre(entry)), isTrue);
    });
  });

  test("the village's top-right house door is reachable and clear", () {
    final village = _region('pathmere_village_1');
    final door = village.interactionZones.singleWhere(
      (zone) => zone.id == 'aster_house_door',
    );

    expect(_overlapsAnySolid(village, door), isFalse);
    expect(door.bounds.left, greaterThanOrEqualTo(village.bounds.left));
    expect(door.bounds.top, greaterThanOrEqualTo(village.bounds.top));
    expect(door.bounds.right, lessThanOrEqualTo(village.bounds.right));
    expect(door.bounds.bottom, lessThanOrEqualTo(village.bounds.bottom));

    // The door zone sits directly under the large top-right house footprint.
    final building = village.solidAreas.firstWhere(
      (solid) =>
          solid.left == 511 &&
          solid.top == -501 &&
          solid.width == 207 &&
          solid.height == 205,
    );
    expect(door.bounds.top, closeTo(building.bottom, 1e-9));
    expect(door.bounds.left, greaterThan(building.left));
    expect(door.bounds.right, lessThan(building.right));

    final reachable = _reachability(village);
    expect(
      reachable(const WorldPoint(x: 618, y: -280)),
      isTrue,
      reason: 'house door forecourt is unreachable from the spawn',
    );
  });
}
