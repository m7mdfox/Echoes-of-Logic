import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/dialogue_sequence_json_codec.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_repository.dart';
import 'package:echoes_of_logic/features/dialogue/domain/dialogue_sequence.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Directory containing bundled dialogue JSON assets.
const String dialogueAssetDirectory = 'assets/game_data/dialogues';

/// Loads [DialogueSequence]s from bundled JSON assets.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and missing or malformed content surfaces as a
/// [ContentFailure].
final class AssetDialogueRepository implements DialogueRepository {
  AssetDialogueRepository({
    required AssetTextSource textSource,
    DialogueSequenceJsonCodec codec = const DialogueSequenceJsonCodec(),
    String assetDirectory = dialogueAssetDirectory,
  }) : _textSource = textSource,
       _codec = codec,
       _assetDirectory = assetDirectory;

  final AssetTextSource _textSource;
  final DialogueSequenceJsonCodec _codec;
  final String _assetDirectory;

  @override
  Future<DialogueSequence> loadDialogue(String dialogueId) async {
    final assetPath = '$_assetDirectory/$dialogueId.json';
    final source = await _textSource.readText(assetPath);
    final sequence = _codec.decode(source);
    if (sequence.id != dialogueId) {
      throw ContentFailure(
        'Dialogue asset "$assetPath": expected id "$dialogueId", '
        'found "${sequence.id}"',
        code: 'dialogue_id_mismatch',
      );
    }
    return sequence;
  }
}
