import 'package:echoes_of_logic/features/exploration/domain/interaction_zone_locator.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  WorldInteractionZone zone(String id, double left, double top) =>
      WorldInteractionZone(
        id: id,
        bounds: WorldBounds(
          left: left,
          top: top,
          right: left + 100,
          bottom: top + 100,
        ),
        dialogueId: '$id-dialogue',
        promptLabel: 'Read $id',
      );

  test('returns null when no zone contains the point', () {
    const locator = InteractionZoneLocator();

    expect(
      locator.locate(<WorldInteractionZone>[
        zone('a', 0, 0),
      ], const WorldPoint(x: 500, y: 500)),
      isNull,
    );
  });

  test('returns the first matching zone in definition order', () {
    const locator = InteractionZoneLocator();
    final first = zone('first', 0, 0);
    final second = zone('second', 50, 50);

    expect(
      locator.locate(<WorldInteractionZone>[
        first,
        second,
      ], const WorldPoint(x: 60, y: 60)),
      same(first),
    );
  });

  test('finds a later zone when only it contains the point', () {
    const locator = InteractionZoneLocator();
    final first = zone('first', 0, 0);
    final second = zone('second', 200, 200);

    expect(
      locator.locate(<WorldInteractionZone>[
        first,
        second,
      ], const WorldPoint(x: 250, y: 250)),
      same(second),
    );
  });
}
