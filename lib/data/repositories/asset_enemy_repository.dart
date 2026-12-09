import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/enemy_json_codec.dart';
import 'package:echoes_of_logic/features/combat/domain/combat_content.dart';
import 'package:echoes_of_logic/features/combat/domain/enemy_definition.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

/// Bundled enemy documents, in stable content order.
const List<String> enemyAssetPaths = <String>[
  'assets/game_data/enemies/watercooler.json',
  'assets/game_data/enemies/pathmere_boss.json',
];

/// Loads authored enemies from bundled JSON files.
final class AssetEnemyRepository implements EnemyRepository {
  AssetEnemyRepository({
    required AssetTextSource textSource,
    EnemyJsonCodec codec = const EnemyJsonCodec(),
    List<String> assetPaths = enemyAssetPaths,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPaths = List<String>.unmodifiable(assetPaths);

  final AssetTextSource _textSource;
  final EnemyJsonCodec _codec;
  final List<String> _assetPaths;

  @override
  Future<List<EnemyDefinition>> loadEnemies() async {
    final enemies = <EnemyDefinition>[];
    final ids = <String>{};
    for (final path in _assetPaths) {
      final source = await _textSource.readText(path);
      final enemy = _codec.decode(source);
      if (!ids.add(enemy.id)) {
        throw ContentFailure(
          'Enemy asset "$path" duplicates id "${enemy.id}".',
          code: 'duplicate_enemy_id',
        );
      }
      enemies.add(enemy);
    }
    return List<EnemyDefinition>.unmodifiable(enemies);
  }
}
