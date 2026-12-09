import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Player-selected accessibility and control preferences.
final class SettingsState {
  const SettingsState({
    this.dialogueFontScale = 1.0,
    this.interactKey = LogicalKeyboardKey.keyE,
    this.inventoryKey = LogicalKeyboardKey.keyI,
    this.pauseKey = LogicalKeyboardKey.escape,
  }) : assert(
         dialogueFontScale == 0.85 ||
             dialogueFontScale == 1.0 ||
             dialogueFontScale == 1.2 ||
             dialogueFontScale == 1.35,
       );

  static const List<double> fontScales = <double>[0.85, 1.0, 1.2, 1.35];

  final double dialogueFontScale;
  final LogicalKeyboardKey interactKey;
  final LogicalKeyboardKey inventoryKey;
  final LogicalKeyboardKey pauseKey;

  SettingsState copyWith({
    double? dialogueFontScale,
    LogicalKeyboardKey? interactKey,
    LogicalKeyboardKey? inventoryKey,
    LogicalKeyboardKey? pauseKey,
  }) => SettingsState(
    dialogueFontScale: dialogueFontScale ?? this.dialogueFontScale,
    interactKey: interactKey ?? this.interactKey,
    inventoryKey: inventoryKey ?? this.inventoryKey,
    pauseKey: pauseKey ?? this.pauseKey,
  );
}

/// Owns the current settings. It is application-scoped so Home and the
/// overworld share the same values.
final class SettingsController extends Notifier<SettingsState> {
  @override
  SettingsState build() => const SettingsState();

  void setDialogueFontScale(double scale) {
    if (!SettingsState.fontScales.contains(scale)) {
      throw ArgumentError.value(
        scale,
        'scale',
        'is not a supported font scale',
      );
    }
    state = state.copyWith(dialogueFontScale: scale);
  }

  void setInteractKey(LogicalKeyboardKey key) {
    state = state.copyWith(interactKey: _unique(key, state.interactKey));
  }

  void setInventoryKey(LogicalKeyboardKey key) {
    state = state.copyWith(inventoryKey: _unique(key, state.inventoryKey));
  }

  void setPauseKey(LogicalKeyboardKey key) {
    state = state.copyWith(pauseKey: _unique(key, state.pauseKey));
  }

  /// Keeps bindings distinct so one press cannot run two actions.
  LogicalKeyboardKey _unique(
    LogicalKeyboardKey candidate,
    LogicalKeyboardKey current,
  ) {
    final used = <LogicalKeyboardKey>{
      state.interactKey,
      state.inventoryKey,
      state.pauseKey,
    }..remove(current);
    return used.contains(candidate) ? current : candidate;
  }

  void reset() {
    state = const SettingsState();
  }
}

final settingsControllerProvider =
    NotifierProvider<SettingsController, SettingsState>(SettingsController.new);
