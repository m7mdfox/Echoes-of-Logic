/// Application-wide, non-localised constants.
abstract final class AppConstants {
  static const String appName = 'Echoes of Logic';
  static const String tagline = 'A 2D top-down pixel-art RPG';

  /// Current delivery milestone, displayed on `HomeScreen` only.
  ///
  /// Documentation copy: no gameplay logic branches on this value. Update it
  /// with the handoff entry when a phase changes what the repository ships.
  static const String phaseLabel = 'Phase 8B · Combat, Regions & Interiors';

  /// Region the game starts in when no save is being continued.
  ///
  /// Region ids are matched against the asset catalog in
  /// `asset_world_definition_repository.dart`; keeping the default here means
  /// the screen and the save/continue path never use string literals.
  static const String initialRegionId = 'pathmere_village_1';

  /// Slot identity used by the single local save written today.
  ///
  /// Multi-slot selection is not implemented; the id exists so save rows and
  /// repository calls never use string literals.
  static const String primarySaveSlot = 'primary';

  /// State schema version stored with every local save.
  ///
  /// It is written into each save row and compared on load, so an incompatible
  /// save surfaces a `StorageFailure` instead of being decoded incorrectly.
  /// Bump it whenever the persisted shape changes and add a migration.
  ///
  /// Revision 2 added the `quests_json` column. `SaveDatabase.onUpgrade` adds it
  /// to existing databases and rewrites their rows to this revision with empty
  /// quest progress, so a v1 save keeps its region, position and inventory.
  static const int saveSchemaVersion = 2;
}
