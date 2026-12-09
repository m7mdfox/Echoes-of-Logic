import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/inventory/domain/inventory_item.dart';
import 'package:echoes_of_logic/features/inventory/domain/item_definition.dart';

/// Decodes one schema version 1 item JSON document.
final class ItemJsonCodec {
  const ItemJsonCodec();

  static const int supportedSchemaVersion = 1;
  static const List<String> _fields = <String>[
    'schemaVersion',
    'id',
    'name',
    'category',
    'price',
    'healHp',
    'restoreStamina',
    'description',
  ];

  ItemDefinition decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw ContentFailure(
        '$jsonDocumentRoot: malformed JSON: ${error.message}',
        code: 'malformed_json',
      );
    }

    final root = readJsonObject(decoded, jsonDocumentRoot);
    rejectUnknownJsonFields(root, _fields, jsonDocumentRoot);
    requireJsonSchemaVersion(root, supported: supportedSchemaVersion);

    final categoryText = readJsonString(
      root,
      'category',
      jsonDocumentRoot,
    ).trim();
    final category = switch (categoryText) {
      'consumable' => ItemCategory.consumable,
      'key_item' => ItemCategory.keyItem,
      _ => throw ContentFailure(
        r'$.category: expected "consumable" or "key_item"',
        code: 'invalid_value',
      ),
    };

    try {
      return ItemDefinition(
        id: readJsonString(root, 'id', jsonDocumentRoot),
        name: readJsonString(root, 'name', jsonDocumentRoot),
        category: category,
        description: readJsonString(root, 'description', jsonDocumentRoot),
        price: root.containsKey('price')
            ? readJsonInteger(root, 'price', jsonDocumentRoot)
            : 0,
        healHp: root.containsKey('healHp')
            ? readJsonInteger(root, 'healHp', jsonDocumentRoot)
            : 0,
        restoreStamina: root.containsKey('restoreStamina')
            ? readJsonInteger(root, 'restoreStamina', jsonDocumentRoot)
            : 0,
      );
    } on ArgumentError catch (error) {
      throw invalidJsonValue(jsonDocumentRoot, error);
    }
  }
}
