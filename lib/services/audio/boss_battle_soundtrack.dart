import 'boss_soundtrack.dart';


/// Alias for [BossSoundtrack], named after the boss-battle route.
///
/// Kept as a distinct type so callers that spell the soundtrack either way
/// resolve to the same Final Fantasy VII boss track.
class BossBattleSoundtrack extends BossSoundtrack {
  BossBattleSoundtrack({super.player});
}
