import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/quest_definition_json_codec.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_definition.dart';
import 'package:echoes_of_logic/features/quests/domain/quest_repository.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Bundled quest content for the initial region.
const String questAssetPath = 'assets/game_data/quests/pathmere_chapter_1.json';

/// Loads [QuestDefinition]s from the bundled quest JSON asset.
///
/// Reading and decoding stay inside this implementation: callers only see the
/// domain contract, and missing or malformed content surfaces as a
/// [ContentFailure].
final class AssetQuestRepository implements QuestRepository {
  AssetQuestRepository({
    required AssetTextSource textSource,
    QuestDefinitionJsonCodec codec = const QuestDefinitionJsonCodec(),
    String assetPath = questAssetPath,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPath = assetPath;

  final AssetTextSource _textSource;
  final QuestDefinitionJsonCodec _codec;
  final String _assetPath;

  @override
  Future<List<QuestDefinition>> loadQuests() async {
    final source = await _textSource.readText(_assetPath);
    final quests = _codec.decode(source);
    if (quests.isEmpty) {
      throw const ContentFailure(
        'Quest asset contains no quests.',
        code: 'quest_content_empty',
      );
    }
    return quests;
  }
}
