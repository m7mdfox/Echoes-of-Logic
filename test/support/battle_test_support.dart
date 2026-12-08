import 'dart:async';

import 'package:echoes_of_logic/game/characters/character_animation_resources.dart';
import 'package:echoes_of_logic/game/characters/character_animation_resources_loader.dart';
import 'package:echoes_of_logic/services/assets/battle_sequence_frames.dart';
import 'package:echoes_of_logic/services/assets/battle_sequence_loader.dart';
import 'package:echoes_of_logic/services/audio/battle_soundtrack.dart';

/// Records every call the battle soundtrack makes into the audio backend.
final class RecordingLoopingTrackPlayer implements LoopingTrackPlayer {
  int prepareCalls = 0;
  int playCalls = 0;
  int pauseCalls = 0;
  int resumeCalls = 0;
  int stopCalls = 0;
  int disposeCalls = 0;

  @override
  Future<void> prepare() async => prepareCalls++;

  @override
  Future<void> play() async => playCalls++;

  @override
  Future<void> pause() async => pauseCalls++;

  @override
  Future<void> resume() async => resumeCalls++;

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<void> dispose() async => disposeCalls++;
}

/// Never resolves: widget tests exercise the stage's fallback rendering instead
/// of decoding the real PNG sequences (which needs the real event loop).
final class PendingBattleSequenceLoader implements BattleSequenceLoader {
  final Completer<BattleSequenceFrames> _background =
      Completer<BattleSequenceFrames>();
  final Completer<BattleSequenceFrames> _box =
      Completer<BattleSequenceFrames>();

  @override
  Future<BattleSequenceFrames> loadBattleBackground() => _background.future;

  @override
  Future<BattleSequenceFrames> loadBattleBox() => _box.future;
}

/// Never resolves, so the stage keeps its placeholder protagonist silhouette.
final class PendingCharacterAnimationResourcesLoader
    implements CharacterAnimationResourcesLoader {
  @override
  Future<CharacterAnimationResources> loadCharacter(String characterId) =>
      Completer<CharacterAnimationResources>().future;
}
