// ignore_for_file: invalid_use_of_internal_member

import 'package:echoes_of_logic/core/events/game_event_bus.dart';
import 'package:echoes_of_logic/game/echoes_game.dart';
import 'package:echoes_of_logic/game/input/virtual_joystick.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/src/events/flame_game_mixins/multi_drag_dispatcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<EchoesGame> pumpGame(WidgetTester tester, Size viewport) async {
    tester.view.physicalSize = viewport;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final game = EchoesGame(eventBus: eventBus);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return game;
  }

  VirtualJoystick joystickOf(EchoesGame game) {
    return game.camera.viewport.children.whereType<VirtualJoystick>().single;
  }

  testWidgets('standard phone viewport uses base sizing', (tester) async {
    final game = await pumpGame(tester, const Size(800, 600));
    final joystick = joystickOf(game);

    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(bg.radius, closeTo(56, 1e-3));
    expect(joystick.knob, isA<CircleComponent>());
    final knob = joystick.knob! as CircleComponent;
    expect(knob.radius, closeTo(22, 1e-3));
    expect(joystick.knobRadius, closeTo(34, 1e-3));
    expect(joystick.scaleFactor, closeTo(1.0, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('tablet viewport scales up', (tester) async {
    final game = await pumpGame(tester, const Size(1024, 768));
    final joystick = joystickOf(game);

    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(bg.radius, greaterThan(56));
    expect(bg.radius, closeTo(56 * 1.28, 1e-3));
    expect(joystick.knob, isA<CircleComponent>());
    final knob = joystick.knob! as CircleComponent;
    expect(knob.radius, closeTo(22 * 1.28, 1e-3));
    expect(joystick.knobRadius, closeTo(34 * 1.28, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('very large viewport clamps to max scale', (tester) async {
    final game = await pumpGame(tester, const Size(4000, 3000));
    final joystick = joystickOf(game);

    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(bg.radius, closeTo(56 * 1.6, 1e-3));
    expect(joystick.scaleFactor, closeTo(1.6, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('small viewport clamps to min scale', (tester) async {
    final game = await pumpGame(tester, const Size(200, 150));
    final joystick = joystickOf(game);

    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(bg.radius, closeTo(56 * 0.8, 1e-3));
    expect(joystick.scaleFactor, closeTo(0.8, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('base and knob scale proportionally', (tester) async {
    final game = await pumpGame(tester, const Size(1024, 768));
    final joystick = joystickOf(game);

    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(joystick.knob, isA<CircleComponent>());
    final knob = joystick.knob! as CircleComponent;
    final ratio = bg.radius / knob.radius;
    expect(ratio, closeTo(56 / 22, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('joystick stays within screen boundaries', (tester) async {
    for (final viewport in <Size>[
      const Size(800, 600),
      const Size(1280, 960),
    ]) {
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1;

      final eventBus = GameEventBus();
      final game = EchoesGame(eventBus: eventBus);

      await tester.pumpWidget(
        MaterialApp(home: GameWidget<EchoesGame>(game: game)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      final joystick = joystickOf(game);

      // The component is center-anchored, so its on-screen rect is
      // [position +/- size/2]; verify that full rect stays in the viewport.
      expect(
        joystick.position.x - joystick.size.x / 2,
        greaterThanOrEqualTo(0),
      );
      expect(
        joystick.position.y - joystick.size.y / 2,
        greaterThanOrEqualTo(0),
      );
      expect(
        joystick.position.x + joystick.size.x / 2,
        lessThanOrEqualTo(viewport.width),
      );
      expect(
        joystick.position.y + joystick.size.y / 2,
        lessThanOrEqualTo(viewport.height),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      eventBus.dispose();
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    }
  });

  testWidgets('dynamic viewport resize recalculates sizing', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final eventBus = GameEventBus();
    addTearDown(eventBus.dispose);
    final game = EchoesGame(eventBus: eventBus);

    await tester.pumpWidget(
      MaterialApp(home: GameWidget<EchoesGame>(game: game)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    var joystick = joystickOf(game);
    expect(joystick.scaleFactor, closeTo(1.0, 1e-3));

    tester.view.physicalSize = const Size(1280, 960);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    joystick = joystickOf(game);
    expect(joystick.scaleFactor, closeTo(1.6, 1e-3));
    expect(joystick.background, isA<CircleComponent>());
    final bg = joystick.background! as CircleComponent;
    expect(bg.radius, closeTo(56 * 1.6, 1e-3));
    expect(joystick.knob, isA<CircleComponent>());
    final knob = joystick.knob! as CircleComponent;
    expect(knob.radius, closeTo(22 * 1.6, 1e-3));
    expect(joystick.knobRadius, closeTo(34 * 1.6, 1e-3));
    expect(joystick.position.x - joystick.size.x / 2, greaterThanOrEqualTo(0));
    expect(joystick.position.y - joystick.size.y / 2, greaterThanOrEqualTo(0));
    expect(joystick.position.x + joystick.size.x / 2, lessThanOrEqualTo(1280));
    expect(joystick.position.y + joystick.size.y / 2, lessThanOrEqualTo(960));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('input behavior preserved when scaled (drag gesture)', (
    tester,
  ) async {
    final game = await pumpGame(tester, const Size(1024, 768));
    final joystick = joystickOf(game);

    await tester.pump(const Duration(milliseconds: 50));

    final dispatcher = game.firstChild<MultiDragDispatcher>()!;

    final center = joystick.position;

    dispatcher.handleDragStart(
      1,
      DragStartDetails(
        globalPosition: Offset(center.x, center.y),
        localPosition: Offset(center.x, center.y),
      ),
    );
    await tester.pump();

    dispatcher.handleDragUpdate(
      1,
      DragUpdateDetails(
        globalPosition: Offset(center.x + 40, center.y),
        localPosition: Offset(center.x + 40, center.y),
        delta: const Offset(40, 0),
      ),
    );
    await tester.pump();

    expect(joystick.relativeDelta.x, greaterThan(0));
    expect(joystick.relativeDelta.y, closeTo(0, 1e-3));

    dispatcher.handleDragEnd(1, DragEndDetails());
    await tester.pump();

    expect(joystick.relativeDelta.x, closeTo(0, 1e-3));
    expect(joystick.relativeDelta.y, closeTo(0, 1e-3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('background and knob sizes, paints, and travel stay consistent', (
    tester,
  ) async {
    for (final viewport in <Size>[
      const Size(800, 600),
      const Size(1024, 768),
      const Size(200, 150),
      const Size(4000, 3000),
    ]) {
      final game = await pumpGame(tester, viewport);
      final joystick = joystickOf(game);
      final bg = joystick.background! as CircleComponent;
      final knob = joystick.knob! as CircleComponent;

      expect(bg.size, equals(Vector2.all(bg.radius * 2)));
      expect(knob.size, equals(Vector2.all(knob.radius * 2)));
      expect(
        bg.paint.color.toARGB32(),
        equals(const Color(0x66101820).toARGB32()),
      );
      expect(
        knob.paint.color.toARGB32(),
        equals(const Color(0xCCE6E2D3).toARGB32()),
      );
      expect(
        bg.paint.color.toARGB32(),
        isNot(equals(knob.paint.color.toARGB32())),
      );
      expect(
        joystick.knobRadius + knob.radius,
        lessThanOrEqualTo(bg.radius + 1e-3),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }
  });
}
