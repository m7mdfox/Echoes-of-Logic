import 'package:echoes_of_logic/app/providers/game_providers.dart';
import 'package:echoes_of_logic/core/commands/game_command.dart';
import 'package:echoes_of_logic/core/commands/game_command_bus.dart';
import 'package:echoes_of_logic/features/inventory/application/inventory_controller.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_stack.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_effect.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GameCommandBus commandBus;
  late List<GameCommand> commands;

  final herb = InventoryItem(
    id: 'herb',
    name: 'Healing Herb',
    description: 'A bitter leaf that closes small wounds.',
    effect: RestoreHealthEffect(amount: 5),
  );
  final stone = InventoryItem(
    id: 'stone',
    name: 'Grey Stone',
    description: 'A plain stone.',
  );

  Future<void> flushCommands() => Future<void>.delayed(Duration.zero);

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [gameCommandBusProvider.overrideWithValue(commandBus)],
    );
    addTearDown(container.dispose);
    return container;
  }

  setUp(() {
    commandBus = GameCommandBus();
    commands = <GameCommand>[];
    commandBus.commands.listen(commands.add);
  });

  tearDown(() async {
    await commandBus.dispose();
  });

  test('starts with a genuinely empty bag', () {
    final container = createContainer();

    expect(container.read(inventoryControllerProvider).isEmpty, isTrue);
    expect(container.read(inventoryControllerProvider).isOpen, isFalse);
  });

  test('open pauses movement once and close resumes once', () async {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);

    controller.open();
    await flushCommands();

    expect(container.read(inventoryControllerProvider).isOpen, isTrue);
    expect(commands, hasLength(1));
    expect((commands.single as SetPlayerMovementEnabled).enabled, isFalse);

    controller.close();
    await flushCommands();

    expect(container.read(inventoryControllerProvider).isOpen, isFalse);
    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });

  test('reopening or reclosing an unchanged overlay sends nothing', () async {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);

    controller.close();
    await flushCommands();
    expect(commands, isEmpty);

    controller.open();
    controller.open();
    await flushCommands();
    expect(commands, hasLength(1));
  });

  test('add merges quantities by identity and selects the first item', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);

    controller.add(herb, quantity: 2);
    controller.add(herb);
    controller.add(stone);

    final state = container.read(inventoryControllerProvider);
    expect(state.stacks, hasLength(2));
    expect(state.stacks.first.item.id, 'herb');
    expect(state.stacks.first.quantity, 3);
    expect(state.stacks.last.quantity, 1);
    expect(state.selectedItemId, 'herb');
  });

  test('add rejects a non-positive quantity', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);

    expect(() => controller.add(herb, quantity: 0), throwsArgumentError);
    expect(() => controller.add(herb, quantity: -2), throwsArgumentError);
  });

  test('select ignores absent identities and null clears the selection', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    controller.add(herb);

    controller.select('absent');
    expect(container.read(inventoryControllerProvider).selectedItemId, 'herb');

    controller.select(null);
    expect(container.read(inventoryControllerProvider).selectedItemId, isNull);
  });

  test('consuming an item without an effect changes nothing', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    controller.add(stone, quantity: 2);

    expect(controller.consumeSelected(), isNull);
    expect(
      container.read(inventoryControllerProvider).stacks.single.quantity,
      2,
    );
  });

  test('consuming a usable item decrements and returns its effect', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    controller.add(herb, quantity: 2);

    final effect = controller.consumeSelected();

    expect(effect, RestoreHealthEffect(amount: 5));
    expect(
      container.read(inventoryControllerProvider).stacks.single.quantity,
      1,
    );
  });

  test('consuming the last unit removes the stack and moves selection', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    controller.add(herb);
    controller.add(stone);

    expect(controller.consumeSelected(), isNotNull);

    final state = container.read(inventoryControllerProvider);
    expect(state.stacks.single.item.id, 'stone');
    expect(state.selectedItemId, 'stone');

    expect(controller.consumeSelected(), isNull);
    expect(container.read(inventoryControllerProvider).selectedItemId, 'stone');
  });

  test('replaceAll swaps the bag and keeps a surviving selection', () async {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    controller.add(herb);

    controller.replaceAll(<InventoryStack>[
      InventoryStack(item: herb, quantity: 4),
      InventoryStack(item: stone, quantity: 1),
    ]);

    var state = container.read(inventoryControllerProvider);
    expect(state.stacks, hasLength(2));
    expect(state.stacks.first.quantity, 4);
    expect(state.selectedItemId, 'herb');

    controller.replaceAll(<InventoryStack>[
      InventoryStack(item: stone, quantity: 2),
    ]);

    state = container.read(inventoryControllerProvider);
    expect(state.stacks.single.item.id, 'stone');
    expect(state.selectedItemId, 'stone');

    controller.replaceAll(const <InventoryStack>[]);
    expect(container.read(inventoryControllerProvider).isEmpty, isTrue);
    expect(container.read(inventoryControllerProvider).selectedItemId, isNull);
  });

  test('replaceAll rejects duplicate item ids', () {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);

    expect(
      () => controller.replaceAll(<InventoryStack>[
        InventoryStack(item: herb, quantity: 1),
        InventoryStack(item: herb, quantity: 2),
      ]),
      throwsArgumentError,
    );
  });

  test('closing inventory keeps movement paused for another owner', () async {
    final container = createContainer();
    final controller = container.read(inventoryControllerProvider.notifier);
    final gate = container.read(movementGateProvider);
    const dialogueOwner = 'dialogue';

    gate.pause(dialogueOwner);
    controller.open();
    await flushCommands();

    expect(commands, hasLength(1), reason: 'pause is already held');

    controller.close();
    await flushCommands();

    expect(commands, hasLength(1), reason: 'dialogue still holds the pause');

    gate.resume(dialogueOwner);
    await flushCommands();

    expect(commands, hasLength(2));
    expect((commands.last as SetPlayerMovementEnabled).enabled, isTrue);
  });
}
