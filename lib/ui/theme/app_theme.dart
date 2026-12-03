import 'package:flutter/material.dart';

/// Core palette for the mysterious-fantasy direction.
///
/// Values are deliberately few and semantic. Feature code should read theme
/// colors rather than raw constants where possible.
abstract final class AppColors {
  static const Color voidBlack = Color(0xFF07090C);
  static const Color deepSlate = Color(0xFF111820);
  static const Color ember = Color(0xFFC9A227);
  static const Color mist = Color(0xFF8FA3AD);
  static const Color parchment = Color(0xFFE6E2D3);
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

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.voidBlack,
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 44,
          fontWeight: FontWeight.w300,
          letterSpacing: 8,
          color: AppColors.parchment,
        ),
        titleMedium: TextStyle(
          fontSize: 16,
          letterSpacing: 2,
          color: AppColors.mist,
        ),
        bodySmall: TextStyle(
          fontSize: 12,
          letterSpacing: 1.2,
          color: AppColors.mist,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
          textStyle: const TextStyle(
            fontSize: 15,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
