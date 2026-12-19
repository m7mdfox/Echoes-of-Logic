/// Asset paths used by the opening sequence and main menu.
abstract final class AppAssets {
  /// Opening soundtrack, played from launch until START GAME is pressed.
  static const String soundtrack = 'assets/audio/music/Dark Sanctuary.mp3';

  /// Looping animated background of the main menu.
  static const String menuVideo = 'assets/menus/menu.mp4';

  /// Existing Pathmere opening background used by the opening cutscene.
  static const String openingCutsceneBackground =
      'assets/maps/regions/pathmere/opening.png';

  /// Deltarune cover art shown on the inspiration screen.
  static const String deltaruneCover = 'assets/images/ui/deltarune_cover.png';

  /// OneShot artwork shown between the tribute screen's two text lines.
  static const String oneshotLogo = 'assets/images/ui/oneshot.png';

  /// Battle music, looped for the whole encounter.
  static const String battleMusic = 'assets/audio/music/Ruder Buster.mp3';

  /// Looping battle background sequence (`BBS_1.png` .. `BBS_100.png`).
  static const String battleBackgroundDirectory =
      'assets/images/environments/Battle Background';

  /// Battle-box entrance flourish (`BBS_0001.png` .. `BBS_0046.png`).
  static const String battleBoxDirectory =
      'assets/images/environments/Battle Box/BATTLE BOX SEQUENCE';

  /// Enemy sprites and atlases.
  static const String enemiesDirectory = 'assets/images/enemies';
}
