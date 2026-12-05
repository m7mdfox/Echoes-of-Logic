import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/game_providers.dart';
import '../../../core/commands/game_command.dart';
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
/// when the dialogue closes. The engine receives that intent through
/// [GameCommandBus], never through a Flutter widget reaching into Flame.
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
      ref
          .read(gameCommandBusProvider)
          .send(const SetPlayerMovementEnabled(enabled: false));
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
  void advance() {
    final session = state.value;
    if (session == null) {
      return;
    }
    if (session.isLastLine) {
      close();
      return;
    }
    state = AsyncData<DialogueSession?>(
      DialogueSession(
        sequence: session.sequence,
        lineIndex: session.lineIndex + 1,
      ),
    );
  }

  /// Closes the dialogue and restores player movement if it was paused.
  void close() {
    _openRequestId++;
    final wasOpen = state.value != null;
    state = const AsyncData<DialogueSession?>(null);
    if (wasOpen) {
      ref
          .read(gameCommandBusProvider)
          .send(const SetPlayerMovementEnabled(enabled: true));
    }
  }
}

final dialogueControllerProvider =
    AsyncNotifierProvider<DialogueController, DialogueSession?>(
      DialogueController.new,
    );
