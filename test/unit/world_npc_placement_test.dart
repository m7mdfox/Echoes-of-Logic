import 'package:echoes_of_logic/features/exploration/domain/world_npc_facing.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_npc_placement.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldNpcPlacement placement({
    String id = 'aster',
    String characterId = 'aster',
    WorldPoint position = const WorldPoint(x: 0, y: 0),
    WorldNpcFacing facing = WorldNpcFacing.down,
    double displayHeight = 64,
  }) {
    return WorldNpcPlacement(
      id: id,
      characterId: characterId,
      position: position,
      facing: facing,
      displayHeight: displayHeight,
    );
  }

  test('trims ids and exposes the placement', () {
    final created = placement(id: '  aster  ', characterId: '  aster  ');

    expect(created.id, 'aster');
    expect(created.characterId, 'aster');
    expect(created.position, const WorldPoint(x: 0, y: 0));
    expect(created.facing, WorldNpcFacing.down);
    expect(created.displayHeight, 64);
  });

  test('rejects blank ids', () {
    expect(() => placement(id: '   '), throwsArgumentError);
    expect(() => placement(characterId: '   '), throwsArgumentError);
  });

  test('rejects non-finite positions', () {
    expect(
      () => placement(position: const WorldPoint(x: double.nan, y: 0)),
      throwsArgumentError,
    );
    expect(
      () => placement(position: const WorldPoint(x: 0, y: double.infinity)),
      throwsArgumentError,
    );
  });

  test('rejects non-positive or non-finite display heights', () {
    expect(() => placement(displayHeight: 0), throwsArgumentError);
    expect(() => placement(displayHeight: -1), throwsArgumentError);
    expect(
      () => placement(displayHeight: double.infinity),
      throwsArgumentError,
    );
  });

  test('compares by value', () {
    expect(placement(), placement());
    expect(placement(), isNot(placement(facing: WorldNpcFacing.left)));
    expect(placement(), isNot(placement(displayHeight: 42)));
  });
}
