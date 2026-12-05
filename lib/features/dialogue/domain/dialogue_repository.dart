import 'dialogue_sequence.dart';

/// Loads authored dialogue sequences by identity.
///
/// Implementations translate missing or malformed content into a
/// `ContentFailure`; callers never see asset or JSON exceptions.
abstract interface class DialogueRepository {
  Future<DialogueSequence> loadDialogue(String dialogueId);
}
