import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/core/commands/movement_gate.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GameCommandBus bus;
  late MovementGate gate;
  late List<GameCommand> commands;

  Future<void> flushCommands() => Future<void>.delayed(Duration.zero);

  setUp(() {
    bus = GameCommandBus();
    gate = MovementGate(bus);
    commands = <GameCommand>[];
    bus.commands.listen(commands.add);
  });

  tearDown(() async {
    await bus.dispose();
  });

  test('pauses once and resumes once for a single owner', () async {
    expect(gate.isPaused, isFalse);

    gate.pause('dialogue');
    await flushCommands();

    expect(gate.isPaused, isTrue);
    expect(commands, hasLength(1));
    expect((commands.single as SetPlayerMovementEnabled).enabled, isFalse);

    gate.resume('dialogue');
    await flushCommands();

    expect(gate.isPaused, isFalse);
    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('holds the pause until every owner has resumed', () async {
    gate.pause('dialogue');
    gate.pause('inventory');
    await flushCommands();

    expect(commands, hasLength(1), reason: 'second pause must not resend');

    gate.resume('dialogue');
    await flushCommands();

    expect(commands, hasLength(1), reason: 'inventory still holds the pause');
    expect(gate.isPaused, isTrue);

    gate.resume('inventory');
    await flushCommands();

    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('ignores repeated pauses from the same owner', () async {
    gate.pause('dialogue');
    gate.pause('dialogue');
    await flushCommands();

    expect(commands, hasLength(1));

    gate.resume('dialogue');
    await flushCommands();

    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('ignores resuming an owner that is not paused', () async {
    gate.resume('inventory');
    await flushCommands();

    expect(commands, isEmpty);
    expect(gate.isPaused, isFalse);
  });
}
