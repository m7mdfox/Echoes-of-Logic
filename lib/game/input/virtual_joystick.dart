import 'dart:ui' show Color, Paint;

import 'package:flame/components.dart';
import 'package:flutter/widgets.dart' show EdgeInsets;

/// Placeholder touch joystick built on Flame's [JoystickComponent].
///
/// The joystick only reports a relative direction; the game wires that value
/// into the player, keeping input and movement responsibilities separate.
///
/// Sizing is responsive: the base radius, knob radius and input [knobRadius]
/// are derived from the available viewport dimensions rather than being a
/// single hardcoded value. A reference viewport of 800x600 logical pixels
/// (the project's standard test/phone-ish baseline) is used to compute a
/// scale factor, clamped to keep the control usable on small phones and
/// bounded on large tablets.
class VirtualJoystick extends JoystickComponent {
  VirtualJoystick()
    : super(
        // Placeholders; real dimensions are applied in [onLoad]/[onGameResize].
        background: CircleComponent(
          radius: _baseBackgroundRadius,
          paint: Paint()..color = const Color(0x66101820),
        ),
        knob: CircleComponent(
          radius: _baseKnobRadius,
          paint: Paint()..color = const Color(0xCCE6E2D3),
        ),
        knobRadius: _baseKnobInputRadius,
        margin: const EdgeInsets.only(left: 32, bottom: 28),
      );

  // Reference (unscaled) dimensions in logical pixels.
  static const double _referenceWidth = 800.0;
  static const double _referenceHeight = 600.0;
  static const double _baseBackgroundRadius = 56.0;
  static const double _baseKnobRadius = 22.0;
  static const double _baseKnobInputRadius = 34.0;
  static const double _baseMarginLeft = 32.0;
  static const double _baseMarginBottom = 28.0;

  // Scale limits.
  static const double _minScale = 0.8;
  static const double _maxScale = 1.6;

  /// Computes the responsive scale factor for a viewport of [size].
  static double scaleFor(Vector2 size) {
    if (size.x <= 0 || size.y <= 0) {
      return 1.0;
    }
    final scale = size.x / _referenceWidth < size.y / _referenceHeight
        ? size.x / _referenceWidth
        : size.y / _referenceHeight;
    if (scale < _minScale) {
      return _minScale;
    }
    if (scale > _maxScale) {
      return _maxScale;
    }
    return scale;
  }

  double _scale = 1.0;

  double get scaleFactor => _scale;

  void _applyScale(Vector2 viewportSize) {
    _scale = scaleFor(viewportSize);
    final background = this.background as CircleComponent?;
    final knob = this.knob as CircleComponent?;
    if (background != null) {
      background.radius = _baseBackgroundRadius * _scale;
      background.size.setValues(background.radius * 2, background.radius * 2);
    }
    if (knob != null) {
      knob.radius = _baseKnobRadius * _scale;
      knob.size.setValues(knob.radius * 2, knob.radius * 2);
    }
    knobRadius = _baseKnobInputRadius * _scale;
    margin = EdgeInsets.only(
      left: _baseMarginLeft * _scale,
      bottom: _baseMarginBottom * _scale,
    );
    size.setValues(
      _baseBackgroundRadius * 2 * _scale,
      _baseBackgroundRadius * 2 * _scale,
    );
  }

  @override
  Future<void> onLoad() async {
    final viewportSize = game.size;
    _applyScale(viewportSize);
    await super.onLoad();
  }

  @override
  void onGameResize(Vector2 gameSize) {
    _applyScale(gameSize);
    super.onGameResize(gameSize);
    // Keep the knob resting at the (possibly resized) centre.
    final knobComponent = knob;
    if (knobComponent != null) {
      knobComponent.position = size / 2;
    }
  }

  @override
  void update(double dt) {
    if (!isMounted) {
      return;
    }
    super.update(dt);
    final knobComponent = knob;
    if (knobComponent != null && delta.isZero()) {
      knobComponent.position = size / 2;
    }
  }
}
