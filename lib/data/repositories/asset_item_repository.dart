import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/item_json_codec.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_definition.dart';
import 'package:echoes_of_logic/services/assets/asset_text_source.dart';

const List<String> itemAssetPaths = <String>[
  'assets/game_data/items/logic_tonic.json',
  'assets/game_data/items/stamina_cell.json',
  'assets/game_data/items/holographic_map_device.json',
  'assets/game_data/items/nias_handmade_map.json',
];

/// Loads authored item definitions from bundled JSON files.
final class AssetItemRepository {
  AssetItemRepository({
    required AssetTextSource textSource,
    ItemJsonCodec codec = const ItemJsonCodec(),
    List<String> assetPaths = itemAssetPaths,
  }) : _textSource = textSource,
       _codec = codec,
       _assetPaths = List<String>.unmodifiable(assetPaths);

  final AssetTextSource _textSource;
  final ItemJsonCodec _codec;
  final List<String> _assetPaths;

  Future<List<ItemDefinition>> loadItems() async {
    final items = <ItemDefinition>[];
    final ids = <String>{};
    for (final path in _assetPaths) {
      final source = await _textSource.readText(path);
      final item = _codec.decode(source);
      if (!ids.add(item.id)) {
        throw ContentFailure(
          'Item asset "$path" duplicates id "${item.id}".',
          code: 'duplicate_item_id',
        );
      }
      items.add(item);
    }
    return List<ItemDefinition>.unmodifiable(items);
  }
}
