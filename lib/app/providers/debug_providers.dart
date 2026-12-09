import 'package:flutter_riverpod/flutter_riverpod.dart';

/// First-battle mercy hint. It is session-scoped and shown once.
final firstBattleMercyTutorialSeenProvider =
    NotifierProvider<FirstBattleMercyTutorialSeen, bool>(
      FirstBattleMercyTutorialSeen.new,
    );

class FirstBattleMercyTutorialSeen extends Notifier<bool> {
  @override
  bool build() => false;

  void markSeen() => state = true;
  void reset() => state = false;
}

/// Debug-only QA invincibility switch.
final debugInvincibilityProvider = NotifierProvider<DebugInvincibility, bool>(
  DebugInvincibility.new,
);

class DebugInvincibility extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool enabled) => state = enabled;
}
