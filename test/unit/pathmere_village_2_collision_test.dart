import 'dart:io';
import 'dart:ui';

import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

// Collision layout of the Pathmere shrine plaza in Village_2.
//
// Footprints below were measured from `Village_2.png` pixel data with the
// world mapping `world = pixel - (800, 600)` (1600x1200 bounds centred on the
// origin), so each solid area matches a single visible object.

const _bodyHalfWidth = 9.0;
const _bodyTopOffset = 9.0;
const _bodyBottomOffset = 21.0;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late final WorldDefinition definition;

  setUpAll(() {
    const codec = WorldDefinitionJsonCodec();
    definition = codec.decode(
      File(
        'assets/maps/regions/pathmere/pathmere_village_2.json',
      ).readAsStringSync(),
    );
  });

  WorldInteractionZone stationConsole() => definition.interactionZones
      .singleWhere((zone) => zone.id == 'navigation_station_console');

  bool inAnySolid(double x, double y) => definition.solidAreas.any(
    (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
  );

  /// True when the player's feet body centred on ([x], [y]) overlaps nothing.
  bool bodyIsFree(double x, double y) {
    final left = x - _bodyHalfWidth;
    final right = x + _bodyHalfWidth;
    final top = y + _bodyTopOffset;
    final bottom = y + _bodyBottomOffset;
    if (left < definition.bounds.left ||
        right > definition.bounds.right ||
        top < definition.bounds.top ||
        bottom > definition.bounds.bottom) {
      return false;
    }
    for (final s in definition.solidAreas) {
      if (right > s.left &&
          left < s.right &&
          bottom > s.top &&
          top < s.bottom) {
        return false;
      }
    }
    return true;
  }

  group('walkable ground', () {
    test('the road, gate and courtyard floor are open', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: 720, y: 0),
        const WorldPoint(x: 0, y: 0),
        const WorldPoint(x: -700, y: 0),
        const WorldPoint(x: -30, y: -55),
        const WorldPoint(x: 0, y: -90),
        const WorldPoint(x: -200, y: -130),
        const WorldPoint(x: 120, y: -120),
        const WorldPoint(x: 0, y: -150),
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isFalse,
          reason: 'ground blocked at ${point.x},${point.y}',
        );
      }
    });

    test('both plaza shoulders are open beside the shrine', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -300, y: -200),
        const WorldPoint(x: -250, y: -170),
        const WorldPoint(x: 200, y: -200),
        const WorldPoint(x: 180, y: -170),
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isFalse,
          reason: 'shoulder blocked at ${point.x},${point.y}',
        );
      }
    });

    test('the staircase between the rails is open', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -30, y: -160),
        const WorldPoint(x: -30, y: -190),
        const WorldPoint(x: -30, y: -220),
        const WorldPoint(x: -30, y: -246),
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isFalse,
          reason: 'stair blocked at ${point.x},${point.y}',
        );
      }
    });

    test('open forest beside and behind the shrine stays walkable', () {
      // The relocated cottages stand over the old -600,-200 and 500,-200
      // samples, so the forest checks now sit clear of them.
      for (final point in <WorldPoint>[
        const WorldPoint(x: -450, y: -450),
        const WorldPoint(x: 400, y: -450),
        const WorldPoint(x: -450, y: -150),
        const WorldPoint(x: 600, y: -300),
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isFalse,
          reason: 'forest blocked at ${point.x},${point.y}',
        );
      }
    });
  });

  group('solid objects', () {
    test('the shrine dome, altar base and its footprint block movement', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: 0, y: -560), // crown plaque
        const WorldPoint(x: -160, y: -420), // dome ring
        const WorldPoint(x: 120, y: -400), // dome ring
        const WorldPoint(x: -40, y: -300), // altar base
        const WorldPoint(x: -140, y: -260), // altar base front
        const WorldPoint(x: 100, y: -260), // altar base front
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isTrue,
          reason: 'shrine not solid at ${point.x},${point.y}',
        );
      }
    });

    test('planters and stair rails block movement', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -180, y: -220), // left planter bed
        const WorldPoint(x: -120, y: -200),
        const WorldPoint(x: 95, y: -220), // right planter bed
        const WorldPoint(x: 140, y: -200),
        const WorldPoint(x: -130, y: -180), // left stair rail
        const WorldPoint(x: 60, y: -180), // right stair rail
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isTrue,
          reason: 'obstacle not solid at ${point.x},${point.y}',
        );
      }
    });

    test('the relocated village cottages block movement', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -502.5, y: -365), // north-west cottage
        const WorldPoint(x: -616.5, y: -185), // west cottage
        const WorldPoint(x: 531.5, y: -369), // north-east cottage
        const WorldPoint(x: 495, y: -153), // east cottage
        const WorldPoint(x: -550.5, y: 177), // south-west cottage
        const WorldPoint(x: 9.5, y: 171), // south cottage
        const WorldPoint(x: -298.5, y: 253), // south cottage
        const WorldPoint(x: 559, y: 165), // south-east cottage
        const WorldPoint(x: 385, y: 289), // furthest south-east cottage
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isTrue,
          reason: 'cottage not solid at ${point.x},${point.y}',
        );
      }
    });

    test('banner monuments and signboards block movement', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -200, y: -545), // left banner head
        const WorldPoint(x: -200, y: -480), // left banner cloth
        const WorldPoint(x: -205, y: -400), // left banner pole
        const WorldPoint(x: -200, y: -300), // left signboard
        const WorldPoint(x: 140, y: -545), // right banner head
        const WorldPoint(x: 140, y: -480), // right banner cloth
        const WorldPoint(x: 140, y: -400), // right banner pole
        const WorldPoint(x: 150, y: -300), // right signboard
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isTrue,
          reason: 'banner/sign not solid at ${point.x},${point.y}',
        );
      }
    });

    test('the side wings, plaza rim and front wall block movement', () {
      for (final point in <WorldPoint>[
        const WorldPoint(x: -300, y: -330), // left wing
        const WorldPoint(x: -345, y: -270),
        const WorldPoint(x: 230, y: -330), // right wing
        const WorldPoint(x: 280, y: -270),
        const WorldPoint(x: -350, y: -200), // left rim
        const WorldPoint(x: -270, y: -135),
        const WorldPoint(x: 280, y: -200), // right rim
        const WorldPoint(x: 200, y: -135),
        const WorldPoint(x: -160, y: -55), // front wall, left of gate
        const WorldPoint(x: 100, y: -55), // front wall, right of gate
        const WorldPoint(x: 0, y: -580), // top border
        const WorldPoint(x: 0, y: 550), // bottom border
      ]) {
        expect(
          inAnySolid(point.x, point.y),
          isTrue,
          reason: 'structure not solid at ${point.x},${point.y}',
        );
      }
    });

    test('the gate opening stays clear between the wall segments', () {
      for (var x = -95.0; x <= 34; x += 4) {
        expect(inAnySolid(x, -55), isFalse, reason: 'gate blocked at $x');
      }
    });
  });

  group('player body', () {
    test('fits through the gate and along the staircase', () {
      for (var x = -88.0; x <= 28; x += 4) {
        expect(bodyIsFree(x, -60), isTrue, reason: 'gate body blocked at $x');
      }
      // Walk up the stairs and back down again.
      for (var y = -150.0; y >= -250; y -= 6) {
        expect(bodyIsFree(-30, y), isTrue, reason: 'stair body blocked at $y');
      }
      for (var y = -150.0; y <= -60; y += 6) {
        expect(bodyIsFree(-30, y), isTrue, reason: 'courtyard body at $y');
      }
    });

    test('reaches every intended area from the spawn', () {
      const step = 4.0;
      final minX = definition.bounds.left;
      final maxX = definition.bounds.right;
      final minY = definition.bounds.top;
      final maxY = definition.bounds.bottom;
      final cols = ((maxX - minX) / step).round();
      final rows = ((maxY - minY) / step).round();

      int index(int cx, int cy) => cy * (cols + 1) + cx;

      final free = List<bool>.filled((cols + 1) * (rows + 1), false);
      for (var cy = 0; cy <= rows; cy++) {
        for (var cx = 0; cx <= cols; cx++) {
          free[index(cx, cy)] = bodyIsFree(minX + cx * step, minY + cy * step);
        }
      }

      final seen = List<bool>.filled(free.length, false);
      final start = index(
        ((definition.spawnPoint.x - minX) / step).round(),
        ((definition.spawnPoint.y - minY) / step).round(),
      );
      expect(free[start], isTrue, reason: 'spawn body overlaps a solid');

      final queue = <int>[start];
      seen[start] = true;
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

      bool reachable(WorldPoint p) =>
          seen[index(
            ((p.x - minX) / step).round(),
            ((p.y - minY) / step).round(),
          )];

      for (final target in <WorldPoint>[
        const WorldPoint(x: 0, y: -90), // courtyard
        const WorldPoint(x: 0, y: -150), // stair foot
        const WorldPoint(x: -30, y: -200), // mid staircase
        const WorldPoint(x: -30, y: -244), // top of the staircase
        const WorldPoint(x: -300, y: -200), // left shoulder
        const WorldPoint(x: 200, y: -200), // right shoulder
        const WorldPoint(x: -400, y: -450), // forest left of the shrine
        const WorldPoint(x: 400, y: -430), // forest right of the shrine
        const WorldPoint(x: -700, y: 0), // far end of the road
        const WorldPoint(x: -90, y: -100), // Aster's talk zone
        const WorldPoint(x: 90, y: -100), // Nia's talk zone
        stationConsole().bounds.center,
      ]) {
        expect(
          reachable(target),
          isTrue,
          reason: 'unreachable ground at ${target.x},${target.y}',
        );
      }

      // The altar base is not walkable ground at all.
      expect(
        reachable(const WorldPoint(x: -40, y: -300)),
        isFalse,
        reason: 'altar base was reachable',
      );
    });
  });

  group('navigation station console', () {
    test('sits at the station entrance between Aster and Nia', () {
      final zone = stationConsole();
      final bounds = zone.bounds;
      expect(zone.isPuzzle, isTrue);
      expect(zone.puzzleId, 'pathmere_navigation_station');
      expect(zone.promptLabel, 'Repair');

      final aster = definition.npcPlacements.singleWhere(
        (npc) => npc.id == 'aster',
      );
      final nia = definition.npcPlacements.singleWhere(
        (npc) => npc.id == 'nia',
      );
      expect(bounds.left, greaterThan(aster.position.x));
      expect(bounds.right, lessThan(nia.position.x));
      expect(bounds.center.x, (aster.position.x + nia.position.x) / 2);
      expect(bounds.top, -250);
      expect(
        definition.solidAreas.any(
          (solid) =>
              solid.bottom == bounds.top &&
              solid.left <= bounds.left &&
              solid.right >= bounds.right,
        ),
        isTrue,
        reason: 'console should touch the south edge of the station solid',
      );
    });

    test('is clear of solids, NPC feet and enemy hitboxes', () {
      final bounds = stationConsole().bounds;
      final console = Rect.fromLTRB(
        bounds.left,
        bounds.top,
        bounds.right,
        bounds.bottom,
      );
      for (final solid in definition.solidAreas) {
        expect(
          console.overlaps(
            Rect.fromLTRB(solid.left, solid.top, solid.right, solid.bottom),
          ),
          isFalse,
          reason:
              'console overlaps an authored solid, including NPC feet: $solid',
        );
      }
      for (final enemy in definition.enemyPlacements) {
        expect(console.overlaps(enemy.hitboxRect), isFalse, reason: enemy.id);
      }
      expect(bodyIsFree(bounds.center.x, bounds.center.y), isTrue);
    });
  });

  group('Aster and Nia', () {
    test('their talk zones overlap no solid', () {
      expect(
        definition.interactionZones
            .where((zone) => zone.dialogueId != null)
            .map((zone) => zone.id),
        <String>['aster_talk', 'nia_talk'],
      );

      for (final zone in definition.interactionZones.where(
        (zone) => zone.dialogueId != null,
      )) {
        for (final solid in definition.solidAreas) {
          final overlaps =
              zone.bounds.left < solid.right &&
              zone.bounds.right > solid.left &&
              zone.bounds.top < solid.bottom &&
              zone.bounds.bottom > solid.top;
          expect(
            overlaps,
            isFalse,
            reason: '${zone.id} overlaps ${solid.left},${solid.top}',
          );
        }
      }
    });

    test('each zone centre is standable ground', () {
      for (final zone in definition.interactionZones) {
        final centerX = (zone.bounds.left + zone.bounds.right) / 2;
        final centerY = (zone.bounds.top + zone.bounds.bottom) / 2;
        expect(
          bodyIsFree(centerX, centerY),
          isTrue,
          reason: '${zone.id} centre is blocked',
        );
      }
    });

    test('their feet footprints block movement', () {
      for (final placement in definition.npcPlacements) {
        expect(
          inAnySolid(placement.position.x, placement.position.y + 32),
          isTrue,
          reason: '${placement.id} feet are not solid',
        );
        expect(
          inAnySolid(placement.position.x, placement.position.y),
          isFalse,
          reason: '${placement.id} sprite centre sits inside a solid',
        );
      }
    });
  });
}
