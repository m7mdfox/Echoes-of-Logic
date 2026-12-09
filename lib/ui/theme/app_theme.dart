import 'package:flutter/material.dart';

/// Core palette for the mysterious-fantasy direction.
///
/// Values are deliberately few and semantic. Feature code should read theme
/// colors rather than raw constants where possible. The palette follows one
/// visual language for every screen: near-black panels, a warm gold highlight
/// for the active element, mist for secondary text and parchment for reading.
abstract final class AppColors {
  static const Color voidBlack = Color(0xFF07090C);
  static const Color deepSlate = Color(0xFF111820);
  static const Color ember = Color(0xFFC9A227);
  static const Color mist = Color(0xFF8FA3AD);
  static const Color parchment = Color(0xFFE6E2D3);

  /// Body of a menu or dialogue panel.
  static const Color panel = Color(0xFF0B1016);

  /// Quiet outline for an unfocused panel.
  static const Color border = Color(0xFF37434D);
}

/// The pixel face installed in `pubspec.yaml`.
const String kPixelFontFamily = 'PressStart2P';

/// Shared chrome for every panel in the game.
///
/// One flat dark body, a hard two-pixel outline and square corners. Battle
/// chrome, dialogue boxes, menus and settings all use this, so a screen never
/// looks like it comes from a different game.
BoxDecoration gamePanelDecoration({
  Color? borderColor,
  double radius = 2,
  Color? color,
}) {
  return BoxDecoration(
    color: color ?? AppColors.panel.withValues(alpha: 0.96),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: borderColor ?? AppColors.border, width: 2),
  );
}

abstract final class AppTheme {
  static ThemeData get dark {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.ember,
          brightness: Brightness.dark,
        ).copyWith(
          primary: AppColors.ember,
          onPrimary: AppColors.voidBlack,
          secondary: AppColors.mist,
          surface: AppColors.deepSlate,
          onSurface: AppColors.parchment,
        );

    const pixelLabel = TextStyle(
      fontFamily: kPixelFontFamily,
      fontSize: 11,
      letterSpacing: 1.4,
      height: 1.4,
      fontWeight: FontWeight.w400,
    );
    final squareShape = WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
    );
    Color borderFor(Set<WidgetState> states) =>
        states.contains(WidgetState.disabled)
        ? AppColors.border.withValues(alpha: 0.45)
        : AppColors.ember.withValues(alpha: 0.85);

    WidgetStateProperty<Color> fillFor(double base) =>
        WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return AppColors.deepSlate.withValues(alpha: 0.45);
          }
          if (states.contains(WidgetState.pressed)) {
            return AppColors.ember.withValues(alpha: 0.30);
          }
          if (states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.focused)) {
            return AppColors.ember.withValues(alpha: 0.20);
          }
          return AppColors.deepSlate.withValues(alpha: base);
        });

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.voidBlack,
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontFamily: kPixelFontFamily,
          fontSize: 44,
          letterSpacing: 8,
          color: AppColors.parchment,
        ),
        titleMedium: TextStyle(
          fontFamily: kPixelFontFamily,
          fontSize: 14,
          letterSpacing: 2,
          color: AppColors.mist,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          letterSpacing: 0.4,
          height: 1.4,
          color: AppColors.parchment,
        ),
        bodyMedium: TextStyle(
          fontSize: 14,
          letterSpacing: 0.3,
          height: 1.4,
          color: AppColors.parchment,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          letterSpacing: 1,
          height: 1.4,
          color: AppColors.mist,
        ),
        labelLarge: pixelLabel,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: fillFor(0.92),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? AppColors.mist.withValues(alpha: 0.6)
                : AppColors.parchment,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(color: borderFor(states), width: 2),
          ),
          shape: squareShape,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          textStyle: const WidgetStatePropertyAll(pixelLabel),
          overlayColor: WidgetStatePropertyAll(
            AppColors.ember.withValues(alpha: 0.12),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(AppColors.ember),
          textStyle: const WidgetStatePropertyAll(pixelLabel),
          shape: squareShape,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: const WidgetStatePropertyAll(AppColors.parchment),
          shape: squareShape,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.ember.withValues(alpha: 0.22)
                : AppColors.deepSlate.withValues(alpha: 0.9),
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? AppColors.ember
                : AppColors.mist,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.selected)
                  ? AppColors.ember
                  : AppColors.border,
              width: 2,
            ),
          ),
          shape: squareShape,
          textStyle: const WidgetStatePropertyAll(pixelLabel),
        ),
      ),
      listTileTheme: const ListTileThemeData(
        iconColor: AppColors.ember,
        textColor: AppColors.parchment,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.ember,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.panel,
        contentTextStyle: const TextStyle(
          fontSize: 13,
          letterSpacing: 0.4,
          color: AppColors.parchment,
        ),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: const BorderSide(color: AppColors.ember, width: 2),
        ),
      ),
    );
  }
}
