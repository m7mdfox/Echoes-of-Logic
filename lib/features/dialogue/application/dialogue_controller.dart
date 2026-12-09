import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../domain/dialogue_emotion.dart';
import '../domain/dialogue_line.dart';
import '../domain/dialogue_sequence.dart';

/// An open dialogue and its current line.
final class DialogueSession {
  const DialogueSession({required this.sequence, required this.lineIndex});

  final DialogueSequence sequence;
  final int lineIndex;

  String get currentLine => sequence.lines[lineIndex];

  /// The authored line being shown, with its speaker and emotion.
  DialogueLine get currentEntry => sequence.entryAt(lineIndex);

  /// Speaker of the current line, which may differ from line to line.
  String get currentSpeaker => sequence.speakerAt(lineIndex);

  /// Emotion of the current line: authored when tagged, otherwise read from
  /// the words so the portrait still reacts to the scene.
  DialogueEmotion get currentEmotion =>
      sequence.emotionAt(lineIndex) ?? DialogueEmotion.fromText(currentLine);

  bool get isLastLine => lineIndex == sequence.lines.length - 1;
}

/// Loads dialogue content and owns the current dialogue session.
///
/// Movement is paused only after a sequence loads successfully, then resumed
/// when the dialogue closes. The pause is held through `MovementGate`, so an
/// open inventory keeps movement paused even if the dialogue closes first.
final class DialogueController extends AsyncNotifier<DialogueSession?> {
  int _openRequestId = 0;
  Completer<bool>? _pendingCompletion;

  @override
  DialogueSession? build() => null;

  /// Loads [dialogueId], pauses player movement, and opens the first line.
  ///
  /// A failed load leaves movement enabled and exposes the error state.
  Future<void> open(String dialogueId) async {
    _completePending(false);
    await _openSequence(dialogueId);
  }

  Future<void> _openSequence(String dialogueId) async {
    final requestId = ++_openRequestId;
    state = const AsyncLoading<DialogueSession?>();
    try {
      final sequence = await ref
          .read(dialogueRepositoryProvider)
          .loadDialogue(dialogueId);
      if (requestId != _openRequestId) {
        return;
      }
      ref.read(movementGateProvider).pause(this);
      state = AsyncData<DialogueSession?>(
        DialogueSession(sequence: sequence, lineIndex: 0),
      );
    } catch (error, stackTrace) {
      if (requestId != _openRequestId) {
        return;
      }
      state = AsyncError<DialogueSession?>(error, stackTrace);
    }
  }

  /// Opens [dialogueId] and resolves when the player finishes or closes it.
  ///
  /// Returns `true` only when the sequence reached its final line and the
  /// player advanced past it. A manual close, a load failure or a replacement
  /// dialogue returns `false`, so a caller can abort a follow-up action.
  Future<bool> openAndWait(String dialogueId) async {
    _completePending(false);
    final completer = Completer<bool>();
    _pendingCompletion = completer;
    await _openSequence(dialogueId);
    if (completer.isCompleted) {
      return false;
    }
    if (state.value == null) {
      _completePending(false);
    }
    return completer.future;
  }

  /// Advances to the next line, closing after the final line.
  ///
  /// Reading past the final line also advances the sequence's linked quest
  /// step, if it names one; closing early does not, so a conversation the
  /// player abandons never completes an objective.
  void advance() {
    final session = state.value;
    if (session == null) {
      return;
    }
    final nextIndex = session.lineIndex + 1;
    if (nextIndex >= session.sequence.lines.length) {
      _recordQuestObjective(session.sequence);
      _completePending(true);
      close();
      return;
    }
    state = AsyncData<DialogueSession?>(
      DialogueSession(sequence: session.sequence, lineIndex: nextIndex),
    );
  }

  void _recordQuestObjective(DialogueSequence sequence) {
    final questId = sequence.questId;
    final questStepId = sequence.questStepId;
    if (questId == null || questStepId == null) {
      return;
    }
    ref
        .read(questControllerProvider.notifier)
        .recordObjective(questId, questStepId);
  }

  /// Closes the dialogue and restores player movement if it was paused.
  void close() {
    _completePending(false);
    _openRequestId++;
    final wasOpen = state.value != null;
    state = const AsyncData<DialogueSession?>(null);
    if (wasOpen) {
      ref.read(movementGateProvider).resume(this);
    }
  }

  void _completePending(bool completed) {
    final pending = _pendingCompletion;
    _pendingCompletion = null;
    if (pending != null && !pending.isCompleted) {
      pending.complete(completed);
    }
  }
}

final dialogueControllerProvider =
    AsyncNotifierProvider<DialogueController, DialogueSession?>(
      DialogueController.new,
    );
