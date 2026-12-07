import 'dart:io';

import 'package:echoes_of_logic/data/serialization/world_definition_json_codec.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_definition.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('Village_2 declares exactly one Corrupted Node placement', () {
    expect(definition.enemyPlacements, hasLength(1));

    final placement = definition.enemyPlacements.single;
    expect(placement.id, 'plaza_corrupted_node');
    expect(placement.enemyId, 'corrupted_node');
    expect(placement.position, const WorldPoint(x: 0, y: -100));
    expect(placement.hitboxSize.width, 36);
    expect(placement.hitboxSize.height, 36);
    expect(placement.displayName, 'Corrupted Node');
  });

  test('the enemy hitbox overlaps no solid, NPC footprint or talk zone', () {
    final placement = definition.enemyPlacements.single;
    final rect = placement.hitboxRect;

    for (final solid in definition.solidAreas) {
      expect(
        placement.overlaps(solid),
        isFalse,
        reason: 'enemy overlaps solid $solid',
      );
    }

    for (final zone in definition.interactionZones) {
      expect(
        rect.left < zone.bounds.right &&
            rect.right > zone.bounds.left &&
            rect.top < zone.bounds.bottom &&
            rect.bottom > zone.bounds.top,
        isFalse,
        reason: 'enemy overlaps zone ${zone.id}',
      );
    }

    for (final npc in definition.npcPlacements) {
      expect(
        rect.contains(Offset(npc.position.x, npc.position.y)),
        isFalse,
        reason: 'enemy covers NPC ${npc.id}',
      );
    }
  });

  test('the enemy sits on walkable ground', () {
    final placement = definition.enemyPlacements.single;
    expect(bodyIsFree(placement.position.x, placement.position.y), isTrue);
  });

  test('the enemy is reachable from the spawn by walking', () {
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

    final placement = definition.enemyPlacements.single;
    bool reachable(WorldPoint p) =>
        seen[index(
          ((p.x - minX) / step).round(),
          ((p.y - minY) / step).round(),
        )];

    expect(
      reachable(placement.position),
      isTrue,
      reason: 'enemy is unreachable from the spawn',
    );
  });
}
