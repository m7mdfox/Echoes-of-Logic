import 'package:echoes_of_logic/core/events/game_event.dart';
import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GameEventBus', () {
    test('delivers events to active subscribers', () async {
      final bus = GameEventBus();
      addTearDown(bus.dispose);

      final received = bus.events.first;
      bus.emit(const GameReady());

      expect(await received, isA<GameReady>());
    });

    test('does not expose a closed stream twice', () async {
      final bus = GameEventBus();
      await bus.dispose();

      // Emitting after disposal must be a no-op rather than a StateError.
      expect(() => bus.emit(const GameReady()), returnsNormally);
    });
  });
}
