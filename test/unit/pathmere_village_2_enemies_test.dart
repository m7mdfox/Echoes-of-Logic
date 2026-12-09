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

  test('Village_2 declares the Watercooler and the far-left boss', () {
    expect(definition.enemyPlacements, hasLength(2));

    final placement = definition.enemyPlacements.singleWhere(
      (enemy) => enemy.id == 'plaza_watercooler',
    );
    expect(placement.enemyId, 'watercooler');
    expect(placement.position, const WorldPoint(x: 0, y: -100));
    expect(placement.hitboxSize.width, 36);
    expect(placement.hitboxSize.height, 36);
    expect(placement.displayName, 'Watercooler');

    final boss = definition.enemyPlacements.singleWhere(
      (enemy) => enemy.id == 'village_2_far_left_boss',
    );
    expect(boss.enemyId, 'pathmere_boss');
    expect(boss.position, const WorldPoint(x: -735, y: 0));
    expect(boss.hitboxSize.width, 56);
    expect(boss.hitboxSize.height, 64);
    expect(boss.displayName, 'Axiom Warden');
  });

  test('every enemy hitbox overlaps no solid, NPC footprint or talk zone', () {
    for (final placement in definition.enemyPlacements) {
      final rect = placement.hitboxRect;

      for (final solid in definition.solidAreas) {
        expect(
          placement.overlaps(solid),
          isFalse,
          reason: '${placement.id} overlaps solid $solid',
        );
      }

      for (final zone in definition.interactionZones) {
        expect(
          rect.left < zone.bounds.right &&
              rect.right > zone.bounds.left &&
              rect.top < zone.bounds.bottom &&
              rect.bottom > zone.bounds.top,
          isFalse,
          reason: '${placement.id} overlaps zone ${zone.id}',
        );
      }

      for (final npc in definition.npcPlacements) {
        expect(
          rect.contains(Offset(npc.position.x, npc.position.y)),
          isFalse,
          reason: '${placement.id} covers NPC ${npc.id}',
        );
      }
    }
  });

  test('every enemy sits on walkable ground', () {
    for (final placement in definition.enemyPlacements) {
      expect(
        bodyIsFree(placement.position.x, placement.position.y),
        isTrue,
        reason: '${placement.id} sits on blocked ground',
      );
    }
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

    bool reachable(WorldPoint p) =>
        seen[index(
          ((p.x - minX) / step).round(),
          ((p.y - minY) / step).round(),
        )];

    for (final placement in definition.enemyPlacements) {
      expect(
        reachable(placement.position),
        isTrue,
        reason: '${placement.id} is unreachable from the spawn',
      );
    }
    expect(
      reachable(const WorldPoint(x: -700, y: 0)),
      isTrue,
      reason: 'the far-left road is not walkable',
    );
  });
}
