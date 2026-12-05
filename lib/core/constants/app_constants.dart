/// Application-wide, non-localised constants.
abstract final class AppConstants {
  static const String appName = 'Echoes of Logic';
  static const String tagline = 'A 2D top-down pixel-art RPG';

  /// Current delivery milestone, displayed on `HomeScreen` only.
  ///
  /// Documentation copy: no gameplay logic branches on this value. Update it
  /// with the handoff entry when a phase changes what the repository ships.
  static const String phaseLabel = 'Phase 4B · Overworld & HUD';

  /// State schema version for future local saves.
  ///
  /// Persistence is not implemented yet; the constant documents the starting
  /// point for migrations when the save layer is introduced.
  static const int saveSchemaVersion = 1;
}
