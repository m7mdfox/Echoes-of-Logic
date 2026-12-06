import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../domain/dialogue_sequence.dart';

/// An open dialogue and its current line.
final class DialogueSession {
  const DialogueSession({required this.sequence, required this.lineIndex});

  final DialogueSequence sequence;
  final int lineIndex;

  String get currentLine => sequence.lines[lineIndex];

  bool get isLastLine => lineIndex == sequence.lines.length - 1;
}

/// Loads dialogue content and owns the current dialogue session.
///
/// Movement is paused only after a sequence loads successfully, then resumed
/// when the dialogue closes. The pause is held through `MovementGate`, so an
/// open inventory keeps movement paused even if the dialogue closes first.
final class DialogueController extends AsyncNotifier<DialogueSession?> {
  int _openRequestId = 0;

  @override
  DialogueSession? build() => null;

  /// Loads [dialogueId], pauses player movement, and opens the first line.
  ///
  /// A failed load leaves movement enabled and exposes the error state.
  Future<void> open(String dialogueId) async {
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
    _openRequestId++;
    final wasOpen = state.value != null;
    state = const AsyncData<DialogueSession?>(null);
    if (wasOpen) {
      ref.read(movementGateProvider).resume(this);
    }
  }
}

final dialogueControllerProvider =
    AsyncNotifierProvider<DialogueController, DialogueSession?>(
      DialogueController.new,
    );
