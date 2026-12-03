import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/widgets.dart' show EdgeInsets;

/// Placeholder touch joystick built on Flame's [JoystickComponent].
///
/// The joystick only reports a relative direction; the game wires that value
/// into the player, keeping input and movement responsibilities separate.
class VirtualJoystick extends JoystickComponent {
  VirtualJoystick()
    : super(
        background: CircleComponent(
          radius: 56,
          paint: Paint()..color = const Color(0x66101820),
        ),
        knob: CircleComponent(
          radius: 22,
          paint: Paint()..color = const Color(0xCCE6E2D3),
        ),
        knobRadius: 34,
        margin: const EdgeInsets.only(left: 32, bottom: 28),
      );
}
