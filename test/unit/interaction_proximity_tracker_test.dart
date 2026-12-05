import 'package:echoes_of_logic/features/exploration/domain/world_bounds.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_interaction_zone.dart';
import 'package:echoes_of_logic/features/exploration/domain/world_point.dart';
import 'package:echoes_of_logic/game/interaction/interaction_proximity_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final zone = WorldInteractionZone(
    id: 'sign',
    bounds: WorldBounds(left: -50, top: -50, right: 50, bottom: 50),
    dialogueId: 'sign-dialogue',
    promptLabel: 'Read sign',
  );

  test('reports entry and exit transitions', () {
    final tracker = InteractionProximityTracker(
      zones: <WorldInteractionZone>[zone],
    );

    final entry = tracker.update(const WorldPoint(x: 0, y: 0));
    expect(entry.changed, isTrue);
    expect(entry.previous, isNull);
    expect(entry.current, same(zone));
    expect(tracker.activeZone, same(zone));

    final stay = tracker.update(const WorldPoint(x: 10, y: 10));
    expect(stay.changed, isFalse);
    expect(stay.current, same(zone));

    final exit = tracker.update(const WorldPoint(x: 200, y: 200));
    expect(exit.changed, isTrue);
    expect(exit.previous, same(zone));
    expect(exit.current, isNull);
    expect(tracker.activeZone, isNull);
  });

  test('reports a transition when moving directly between zones', () {
    final second = WorldInteractionZone(
      id: 'second',
      bounds: WorldBounds(left: 100, top: 100, right: 200, bottom: 200),
      dialogueId: 'second-dialogue',
      promptLabel: 'Read second',
    );
    final tracker = InteractionProximityTracker(
      zones: <WorldInteractionZone>[zone, second],
    );

    tracker.update(const WorldPoint(x: 0, y: 0));
    final transition = tracker.update(const WorldPoint(x: 150, y: 150));

    expect(transition.changed, isTrue);
    expect(transition.previous, same(zone));
    expect(transition.current, same(second));
  });
}
