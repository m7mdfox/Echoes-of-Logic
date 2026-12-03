import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/events/game_event_bus.dart';

/// Single application-scoped channel for engine-to-application events.
///
/// The Flame engine publishes through this bus; UI layers subscribe to it.
/// This keeps the UI from reaching into game components directly.
final gameEventBusProvider = Provider<GameEventBus>((ref) {
  final bus = GameEventBus();
  ref.onDispose(bus.dispose);
  return bus;
});
