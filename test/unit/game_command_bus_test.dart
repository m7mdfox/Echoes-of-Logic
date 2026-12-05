import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('delivers commands to current subscribers', () async {
    final bus = GameCommandBus();
    final received = <GameCommand>[];
    final subscription = bus.commands.listen(received.add);
    addTearDown(() async {
      await subscription.cancel();
      await bus.dispose();
    });

    bus.send(const SetPlayerMovementEnabled(enabled: false));
    bus.send(const SetPlayerMovementEnabled(enabled: true));
    await Future<void>.delayed(Duration.zero);

    expect(received, hasLength(2));
    expect((received.first as SetPlayerMovementEnabled).enabled, isFalse);
    expect((received.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('send is a no-op after disposal', () async {
    final bus = GameCommandBus();
    final received = <GameCommand>[];
    final subscription = bus.commands.listen(received.add);

    await bus.dispose();
    bus.send(const SetPlayerMovementEnabled(enabled: false));
    await Future<void>.delayed(Duration.zero);

    expect(received, isEmpty);
    await subscription.cancel();
  });

  test('dispose is idempotent', () async {
    final bus = GameCommandBus();
    await bus.dispose();
    await bus.dispose();
  });
}
