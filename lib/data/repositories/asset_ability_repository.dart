import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/ability_json_codec.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_content.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_skill_definition.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Bundled ability documents, in stable content order.
const List<String> abilityAssetPaths = <String>[
  'assets/game_data/abilities/logic_pulse.json',
  'assets/game_data/abilities/axiom_dampen.json',
  'assets/game_data/abilities/sleep_vector.json',
];

/// Loads authored abilities from bundled JSON files.
final class AssetAbilityRepository implements AbilityRepository {
  AssetAbilityRepository({
    required AssetTextSource textSource,
    AbilityJsonCodec codec = const AbilityJsonCodec(),
    List<String> assetPaths = abilityAssetPaths,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPaths = List<String>.unmodifiable(assetPaths);

  final AssetTextSource _textSource;
  final AbilityJsonCodec _codec;
  final List<String> _assetPaths;

  @override
  Future<List<CombatSkillDefinition>> loadAbilities() async {
    final skills = <CombatSkillDefinition>[];
    final ids = <String>{};
    for (final path in _assetPaths) {
      final source = await _textSource.readText(path);
      final skill = _codec.decode(source);
      if (!ids.add(skill.id)) {
        throw ContentFailure(
          'Ability asset "$path" duplicates id "${skill.id}".',
          code: 'duplicate_ability_id',
        );
      }
      skills.add(skill);
    }
    return List<CombatSkillDefinition>.unmodifiable(skills);
  }
}
