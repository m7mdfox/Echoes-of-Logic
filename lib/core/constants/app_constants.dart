/// Application-wide, non-localised constants.
abstract final class AppConstants {
  static const String appName = 'Echoes of Logic';
  static const String tagline = 'A 2D top-down pixel-art RPG';

  /// Current delivery phase. Displayed on the placeholder home screen only.
  static const String phaseLabel = 'Phase 1 · Foundation';

  /// State schema version for future local saves.
  ///
  /// Persistence is not implemented yet; the constant documents the starting
  /// point for migrations when the save layer is introduced.
  static const int saveSchemaVersion = 1;
}
