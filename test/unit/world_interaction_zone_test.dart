import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldBounds box() => WorldBounds(left: -10, top: -20, right: 30, bottom: 40);

  WorldInteractionZone zone({
    String id = 'welcome_sign',
    String dialogueId = 'pathmere_welcome_sign',
    String promptLabel = 'Read sign',
    WorldBounds? bounds,
  }) => WorldInteractionZone(
    id: id,
    bounds: bounds ?? box(),
    dialogueId: dialogueId,
    promptLabel: promptLabel,
  );

  test('stores trimmed identity fields and its bounds', () {
    final result = zone(
      id: '  welcome_sign  ',
      dialogueId: '  pathmere_welcome_sign  ',
      promptLabel: '  Read sign  ',
    );

    expect(result.id, 'welcome_sign');
    expect(result.dialogueId, 'pathmere_welcome_sign');
    expect(result.promptLabel, 'Read sign');
    expect(result.bounds, box());
  });

  test('contains points inside and on the edge, but not outside', () {
    final result = zone();

    expect(result.contains(const WorldPoint(x: 0, y: 0)), isTrue);
    expect(result.contains(const WorldPoint(x: -10, y: -20)), isTrue);
    expect(result.contains(const WorldPoint(x: 30, y: 40)), isTrue);
    expect(result.contains(const WorldPoint(x: -10.01, y: 0)), isFalse);
    expect(result.contains(const WorldPoint(x: 0, y: 40.01)), isFalse);
  });

  test('rejects blank identity fields', () {
    expect(() => zone(id: '   '), throwsArgumentError);
    expect(() => zone(dialogueId: '   '), throwsArgumentError);
    expect(() => zone(promptLabel: '   '), throwsArgumentError);
  });
}
