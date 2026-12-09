import 'boss_soundtrack.dart';

import 'looping_soundtrack.dart';

/// Alias for [BossSoundtrack], named after the boss music.
class BossMusicSoundtrack extends BossSoundtrack {
  BossMusicSoundtrack({LoopingTrackPlayer? player}) : super(player: player);
}
