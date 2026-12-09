import 'looping_soundtrack.dart';

export 'looping_soundtrack.dart'
    show AudioplayersLoopingTrackPlayer, LoopingTrackPlayer;

/// Looping battle music.
///
/// The lifecycle lives in [LoopingSoundtrack]; this type only names the track.
class BattleSoundtrack extends LoopingSoundtrack {
  BattleSoundtrack({LoopingTrackPlayer? player})
    : super(trackSource: assetSource, player: player);

  /// [AssetSource] paths are relative to the `assets/` directory.
  static const String assetSource = 'audio/music/Ruder Buster.mp3';
}
