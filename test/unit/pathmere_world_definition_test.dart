import 'dart:io';

import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pathmere village world definition', () {
    late final WorldDefinition definition;

    setUpAll(() {
      final file = File('assets/maps/regions/pathmere/pathmere_village_1.json');
      final source = file.readAsStringSync();
      const codec = WorldDefinitionJsonCodec();
      definition = codec.decode(source);
    });

    test('parses the authored JSON with 1600x1200 bounds and clear spawns', () {
      expect(definition.id, 'pathmere_village_1');
      expect(definition.displayName, 'Pathmere');
      expect(definition.objectiveLabel, 'Explore the village');
      expect(definition.bounds.width, closeTo(1600, 1e-9));
      expect(definition.bounds.height, closeTo(1200, 1e-9));
      expect(
        definition.backgroundImageAsset,
        'assets/maps/regions/pathmere/Village_1.png',
      );

      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y),
        isFalse,
      );
      // Turin trailing spawn sits behind the protagonist.
      final turinX = definition.spawnPoint.x;
      final turinY = definition.spawnPoint.y - 48;
      expect(inAnySolid(turinX, turinY), isFalse);
    });

    test('authored welcome-sign zone is reachable and references dialogue', () {
      final zone = definition.interactionZones.single;

      expect(zone.id, 'pathmere_welcome_sign');
      expect(zone.dialogueId, 'pathmere_welcome_sign');
      expect(zone.promptLabel, 'Read sign');
      expect(zone.bounds.left, closeTo(505, 1e-9));
      expect(zone.bounds.top, closeTo(-106, 1e-9));
      expect(zone.bounds.right, closeTo(739, 1e-9));
      expect(zone.bounds.bottom, closeTo(-20, 1e-9));

      final overlapsSolid = definition.solidAreas.any(
        (solid) =>
            zone.bounds.left < solid.right &&
            zone.bounds.right > solid.left &&
            zone.bounds.top < solid.bottom &&
            zone.bounds.bottom > solid.top,
      );
      expect(overlapsSolid, isFalse);
    });

    test('contains full-structure solids (at least 18, no duplicates)', () {
      expect(definition.solidAreas.length, greaterThanOrEqualTo(18));
      expect(
        definition.solidAreas
            .map((s) => (s.left, s.top, s.width, s.height))
            .toSet()
            .length,
        definition.solidAreas.length,
      );
    });

    test('blocks sample points inside structures and borders', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      // Top and bottom perimeter borders.
      expect(inAnySolid(0, -568), isTrue);
      expect(inAnySolid(0, 544), isTrue);

      // Full building/sign bounding boxes (sample centers).
      expect(inAnySolid(-599.5, -227.5), isTrue); // left storefront
      expect(inAnySolid(-365.5, -222), isTrue); // bakery
      expect(inAnySolid(-386.5, -370.5), isTrue); // mint house
      expect(inAnySolid(12, -330), isTrue); // mint house
      expect(inAnySolid(107.5, -200), isTrue); // cafe
      expect(inAnySolid(614.5, -398.5), isTrue); // wooden house
      expect(inAnySolid(622, -157.5), isTrue); // welcome sign
      expect(inAnySolid(-28, 135), isTrue); // shop tent
      expect(inAnySolid(-574 + 90, 150 + 49), isTrue); // south mint house

      // Relocated and newly added cottages, measured from Village_1.png.
      expect(inAnySolid(-393, -405), isTrue); // north cottage
      expect(inAnySolid(-127, -158), isTrue); // mid-row cottage
      expect(inAnySolid(-497, 168), isTrue); // south-west cottage
      expect(inAnySolid(-279, 197), isTrue); // south cottage
      expect(inAnySolid(-556, 350), isTrue); // south-west lower cottage
      expect(inAnySolid(236, 442), isTrue); // south-east lower cottage
    });

    test('the cottage layout leaves every path reachable from the spawn', () {
      const step = 4.0;
      const halfWidth = 9.0;
      const topOffset = 9.0;
      const bottomOffset = 21.0;

      bool bodyIsFree(double x, double y) {
        final left = x - halfWidth;
        final right = x + halfWidth;
        final top = y + topOffset;
        final bottom = y + bottomOffset;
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

      final minX = definition.bounds.left;
      final minY = definition.bounds.top;
      final cols = (definition.bounds.width / step).round();
      final rows = (definition.bounds.height / step).round();
      int index(int cx, int cy) => cy * (cols + 1) + cx;

      final free = List<bool>.filled((cols + 1) * (rows + 1), false);
      for (var cy = 0; cy <= rows; cy++) {
        for (var cx = 0; cx <= cols; cx++) {
          free[index(cx, cy)] = bodyIsFree(minX + cx * step, minY + cy * step);
        }
      }

      final start = index(
        ((definition.spawnPoint.x - minX) / step).round(),
        ((definition.spawnPoint.y - minY) / step).round(),
      );
      expect(free[start], isTrue, reason: 'spawn body overlaps a solid');

      final seen = List<bool>.filled(free.length, false);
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

      bool reachable(WorldPoint p) =>
          seen[index(
            ((p.x - minX) / step).round(),
            ((p.y - minY) / step).round(),
          )];

      for (final target in <WorldPoint>[
        const WorldPoint(x: -720, y: 0), // left return entrance
        const WorldPoint(x: 700, y: 0), // far right of the road
        const WorldPoint(x: 622, y: -63), // welcome-sign forecourt
        const WorldPoint(x: 0, y: -320), // north field between cottages
        const WorldPoint(x: 0, y: 200), // south field
      ]) {
        expect(
          reachable(target),
          isTrue,
          reason: 'unreachable ground at ${target.x},${target.y}',
        );
      }
    });

    test('keeps the main road corridor and spawns walkable', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      for (var x = -700; x <= 700; x += 50) {
        expect(
          inAnySolid(x.toDouble(), 0),
          isFalse,
          reason: 'road blocked at $x',
        );
      }
      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y),
        isFalse,
      );
      expect(
        inAnySolid(definition.spawnPoint.x, definition.spawnPoint.y - 48),
        isFalse,
      );
    });

    test('keeps the left-side return entrance clear of solids', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      const entry = WorldPoint(x: -720, y: 0);
      for (final dx in <double>[-9, 0, 9]) {
        for (final dy in <double>[-6, 0, 6]) {
          expect(
            inAnySolid(entry.x + dx, entry.y + 15 + dy),
            isFalse,
            reason: 'return entrance body blocked at $dx,$dy',
          );
        }
      }
      // Turin trails 48 units behind a right-facing protagonist.
      expect(inAnySolid(entry.x - 48, entry.y + 26), isFalse);
    });
  });

  group('pathmere village 2 world definition', () {
    late final WorldDefinition definition;

    setUpAll(() {
      final file = File('assets/maps/regions/pathmere/pathmere_village_2.json');
      const codec = WorldDefinitionJsonCodec();
      definition = codec.decode(file.readAsStringSync());
    });

    test('parses the authored destination with a right-side entrance', () {
      expect(definition.id, 'pathmere_village_2');
      expect(definition.bounds.width, closeTo(1600, 1e-9));
      expect(definition.bounds.height, closeTo(1200, 1e-9));
      expect(
        definition.backgroundImageAsset,
        'assets/maps/regions/pathmere/Village_2.png',
      );
      expect(definition.spawnPoint.x, greaterThan(600));
      expect(definition.spawnPoint.x, lessThan(definition.bounds.right));
    });

    test('keeps the entrance and companion spawn clear of solids', () {
      bool inAnySolid(double x, double y) => definition.solidAreas.any(
        (s) => x >= s.left && x < s.right && y >= s.top && y < s.bottom,
      );

      final spawn = definition.spawnPoint;
      for (final dx in <double>[-9, 0, 9]) {
        for (final dy in <double>[-6, 0, 6]) {
          expect(
            inAnySolid(spawn.x + dx, spawn.y + 15 + dy),
            isFalse,
            reason: 'entrance body blocked at $dx,$dy',
          );
        }
      }
      // Turin trails 48 units behind a left-facing protagonist.
      expect(inAnySolid(spawn.x + 48, spawn.y + 26), isFalse);

      // The road row remains walkable up to the entrance.
      for (var x = 0.0; x <= spawn.x; x += 40) {
        expect(inAnySolid(x, spawn.y), isFalse, reason: 'road blocked at $x');
      }
    });
  });
}
