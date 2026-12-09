import 'looping_soundtrack.dart';

/// Looping boss-battle music, played while a boss encounter is open.
///
/// The lifecycle lives in [LoopingSoundtrack]: one start per visit, no overlap,
/// and a stop when the player leaves the battle. Normal enemy battles keep using
/// [BattleSoundtrack] (Ruder Buster); this track is reserved for boss battles.
class BossSoundtrack extends LoopingSoundtrack {
  BossSoundtrack({LoopingTrackPlayer? player})
    : super(trackSource: assetSource, player: player);

  /// [AssetSource] paths are relative to the `assets/` directory.
  static const String assetSource =
      'audio/music/FFVII REMAKE Let the Battles Begin A Merc s Job FF VII REMAKE Original Soundtrack 【Audio】 (1).mp3';
}
