import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Pixel-art typography used by the opening sequence and main menu.
///
/// The bundled Press Start 2P face keeps the lettering crisp and blocky instead
/// of falling back to a smooth system font.
abstract final class PixelText {
  static const String fontFamily = 'PressStart2P';

  static TextStyle of({
    required double size,
    Color color = AppColors.parchment,
    double letterSpacing = 1.5,
    double height = 1.6,
  }) {
    return TextStyle(
      fontFamily: fontFamily,
      fontSize: size,
      color: color,
      letterSpacing: letterSpacing,
      height: height,
      fontWeight: FontWeight.w400,
    );
  }
}
