import 'looping_soundtrack.dart';

/// Looping shop music, played while the Pathmere shop is open.
///
/// The lifecycle lives in [LoopingSoundtrack]: one start per visit, no overlap,
/// and a stop when the player leaves the shop.
class ShopSoundtrack extends LoopingSoundtrack {
  ShopSoundtrack({LoopingTrackPlayer? player})
    : super(trackSource: assetSource, player: player);

  /// [AssetSource] paths are relative to the `assets/` directory.
  static const String assetSource =
      'audio/music/Welcome to the Green Room Toby Fox Extended.mp3';
}
