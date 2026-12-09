import 'inventory_item.dart';
import 'item_catalog.dart';
import 'item_definition.dart';

/// Synchronous fallback item content.
///
/// It mirrors `assets/game_data/items/*.json` exactly, so tests and an offline
/// boot can resolve items before the asset repository finishes loading.
final List<ItemDefinition> fallbackItemDefinitions =
    List<ItemDefinition>.unmodifiable(<ItemDefinition>[
      ItemDefinition(
        id: 'logic_tonic',
        name: 'Logic Tonic',
        category: ItemCategory.consumable,
        price: 15,
        healHp: 10,
        description: 'Restores 10 HP with distilled coolant.',
      ),
      ItemDefinition(
        id: 'stamina_cell',
        name: 'Stamina Cell',
        category: ItemCategory.consumable,
        price: 12,
        restoreStamina: 10,
        description: 'Restores 10 Stamina to power logic abilities.',
      ),
      ItemDefinition(
        id: 'health_potion',
        name: 'Health Potion',
        category: ItemCategory.consumable,
        price: 30,
        healHp: 25,
        description: 'A warm red draught that restores 25 HP.',
      ),
      ItemDefinition(
        id: 'energy_potion',
        name: 'Energy Potion',
        category: ItemCategory.consumable,
        price: 24,
        restoreStamina: 25,
        description: 'A bright green draught that restores 25 Stamina.',
      ),
      ItemDefinition(
        id: 'holographic_map_device',
        name: 'Holographic Map Device',
        category: ItemCategory.keyItem,
        description:
            "Aster's wrist-mounted projector displaying Pathmere's restored "
            'transit routes.',
      ),
      ItemDefinition(
        id: 'nias_handmade_map',
        name: "Nia's Handmade Map",
        category: ItemCategory.keyItem,
        description:
            'A crayon-drawn map of Pathmere and places Nia visited with her '
            'parents.',
      ),
    ]);

ItemCatalog fallbackItemCatalog() => ItemCatalog.of(
  fallbackItemDefinitions.map((definition) => definition.toInventoryItem()),
);

ItemDefinition? fallbackItemById(String id) {
  for (final definition in fallbackItemDefinitions) {
    if (definition.id == id) {
      return definition;
    }
  }
  return null;
}
