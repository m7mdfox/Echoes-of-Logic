import 'package:flutter/foundation.dart';

/// Application-wide, non-localised constants.
abstract final class AppConstants {
  static const String appName = 'Echoes of Logic';
  static const String tagline = 'A 2D top-down pixel-art RPG';

  /// Current delivery milestone, displayed on `HomeScreen` only.
  ///
  /// Documentation copy: no gameplay logic branches on this value. Update it
  /// with the handoff entry when a phase changes what the repository ships.
  static const String phaseLabel =
      'Phase 15 — Full Chapter 1 Loop, Status Effects, Shop & SRS ASRs';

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
  /// Revision 3 adds the offline sync queue (`offline_sync_queue` table) for
  /// cloud save and community post synchronisation. Revision 4 adds resolved
  /// overworld enemy placement ids. Revision 5 adds coins and collected
  /// overworld pickup ids. Revision 6 adds the recruited party members.
  /// `SaveDatabase.onUpgrade` migrates existing databases to the current
  /// revision.
  static const int saveSchemaVersion = 6;

  /// Backend base URL override supplied through `--dart-define`.
  static const String _configuredBackendBaseUrl = String.fromEnvironment(
    'BACKEND_BASE_URL',
  );

  /// Default base URL for the Echoes of Logic cloud backend.
  ///
  /// Android emulators cannot reach the host machine through `localhost`, so
  /// they default to `10.0.2.2`. Desktop, web and tests keep `localhost`.
  static String get defaultBackendBaseUrl {
    if (_configuredBackendBaseUrl.isNotEmpty) {
      return _configuredBackendBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8080';
    }
    return 'http://localhost:8080';
  }
}
