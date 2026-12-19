import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/json_reader.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_cell.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/direction.dart';
import 'package:echoes_of_logic/features/puzzles/domain/puzzle_definition.dart';

/// Decodes schema version 2 grid circuit puzzle JSON into [PuzzleDefinition]s.
///
/// The codec validates the JSON shape, grid bounds, unique source/target
/// cells, duplicate coordinates, piece types and directions; semantic rules
/// live in the domain constructors. Every rejection is a [ContentFailure]
/// whose message starts with the JSON path of the offending value, for example
/// `$.puzzles[0].cells[2].sides[0]`.
final class PuzzleDefinitionJsonCodec {
  const PuzzleDefinitionJsonCodec();

  static const int supportedSchemaVersion = 2;

  static const List<String> _rootFields = <String>['schemaVersion', 'puzzles'];
  static const List<String> _puzzleFields = <String>[
    'id',
    'title',
    'description',
    'grid',
    'inventory',
    'cells',
  ];
  static const List<String> _gridFields = <String>['rows', 'cols'];
  static const List<String> _inventoryFields = <String>['type', 'quantity'];
  static const Map<String, List<String>> _cellFieldsByType =
      <String, List<String>>{
        'empty': <String>['row', 'col', 'type'],
        'obstacle': <String>['row', 'col', 'type'],
        'source': <String>['row', 'col', 'type', 'sides', 'baseSignal'],
        'target': <String>['row', 'col', 'type', 'sides', 'targetSignal'],
        'fixedPiece': <String>['row', 'col', 'type', 'sides', 'signalDelta'],
      };

  List<PuzzleDefinition> decode(String source) {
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
    rejectUnknownJsonFields(root, _rootFields, jsonDocumentRoot);
    requireJsonSchemaVersion(root, supported: supportedSchemaVersion);

    final values = readJsonList(root, 'puzzles', jsonDocumentRoot);
    if (values.isEmpty) {
      throw const ContentFailure(
        r'$.puzzles: must not be empty',
        code: 'invalid_value',
      );
    }

    final puzzles = <PuzzleDefinition>[];
    final seenPuzzleIds = <String>{};
    for (var puzzleIndex = 0; puzzleIndex < values.length; puzzleIndex++) {
      final puzzlePath = '$jsonDocumentRoot.puzzles[$puzzleIndex]';
      final puzzleJson = readJsonObject(values[puzzleIndex], puzzlePath);
      rejectUnknownJsonFields(puzzleJson, _puzzleFields, puzzlePath);
      final id = readJsonString(puzzleJson, 'id', puzzlePath).trim();
      if (id.isEmpty) {
        throw ContentFailure(
          '${jsonChildPath(puzzlePath, 'id')}: must not be empty',
          code: 'invalid_value',
        );
      }
      if (!seenPuzzleIds.add(id)) {
        throw ContentFailure(
          '${jsonChildPath(puzzlePath, 'id')}: duplicate puzzle id "$id"',
          code: 'invalid_value',
        );
      }
      final title = readJsonString(puzzleJson, 'title', puzzlePath);
      final description = readJsonString(puzzleJson, 'description', puzzlePath);
      final grid = _decodeGrid(puzzleJson, puzzlePath);
      final inventory = _decodeInventory(puzzleJson, puzzlePath);
      final cells = _decodeCells(puzzleJson, puzzlePath, grid);
      try {
        puzzles.add(
          PuzzleDefinition(
            id: id,
            title: title,
            description: description,
            rows: grid.$1,
            cols: grid.$2,
            cells: cells,
            inventory: inventory,
          ),
        );
      } on ArgumentError catch (error) {
        throw invalidJsonValue(puzzlePath, error);
      }
    }
    return List<PuzzleDefinition>.unmodifiable(puzzles);
  }

  (int, int) _decodeGrid(Map<String, Object?> puzzle, String puzzlePath) {
    final gridPath = jsonChildPath(puzzlePath, 'grid');
    final grid = readJsonObjectField(puzzle, 'grid', puzzlePath);
    rejectUnknownJsonFields(grid, _gridFields, gridPath);
    final rows = readJsonInteger(grid, 'rows', gridPath);
    if (rows < 1) {
      throw ContentFailure(
        '${jsonChildPath(gridPath, 'rows')}: must be at least 1',
        code: 'invalid_value',
      );
    }
    final cols = readJsonInteger(grid, 'cols', gridPath);
    if (cols < 1) {
      throw ContentFailure(
        '${jsonChildPath(gridPath, 'cols')}: must be at least 1',
        code: 'invalid_value',
      );
    }
    return (rows, cols);
  }

  Map<CircuitPieceType, int> _decodeInventory(
    Map<String, Object?> puzzle,
    String puzzlePath,
  ) {
    final inventoryPath = jsonChildPath(puzzlePath, 'inventory');
    final values = readJsonList(puzzle, 'inventory', puzzlePath);
    final inventory = <CircuitPieceType, int>{};
    for (var index = 0; index < values.length; index++) {
      final itemPath = '$inventoryPath[$index]';
      final item = readJsonObject(values[index], itemPath);
      rejectUnknownJsonFields(item, _inventoryFields, itemPath);
      final typePath = jsonChildPath(itemPath, 'type');
      final typeName = readJsonString(item, 'type', itemPath);
      final type = CircuitPieceType.fromJsonName(typeName);
      if (type == null) {
        throw ContentFailure(
          '$typePath: unknown piece type "$typeName"',
          code: 'invalid_value',
        );
      }
      if (inventory.containsKey(type)) {
        throw ContentFailure(
          '$typePath: duplicate piece type "$typeName"',
          code: 'invalid_value',
        );
      }
      final quantity = readJsonInteger(item, 'quantity', itemPath);
      if (quantity < 1) {
        throw ContentFailure(
          '${jsonChildPath(itemPath, 'quantity')}: must be at least 1',
          code: 'invalid_value',
        );
      }
      inventory[type] = quantity;
    }
    return inventory;
  }

  List<CircuitCell> _decodeCells(
    Map<String, Object?> puzzle,
    String puzzlePath,
    (int, int) grid,
  ) {
    final (rows, cols) = grid;
    final cellsPath = jsonChildPath(puzzlePath, 'cells');
    final values = readJsonList(puzzle, 'cells', puzzlePath);
    if (values.isEmpty) {
      throw ContentFailure(
        '$cellsPath: must not be empty',
        code: 'invalid_value',
      );
    }
    final cells = <CircuitCell>[];
    final seenCoordinates = <(int, int)>{};
    var sourceCount = 0;
    var targetCount = 0;
    for (var index = 0; index < values.length; index++) {
      final cellPath = '$cellsPath[$index]';
      final map = readJsonObject(values[index], cellPath);
      final typePath = jsonChildPath(cellPath, 'type');
      final typeName = readJsonString(map, 'type', cellPath);
      final cellFields = _cellFieldsByType[typeName];
      if (cellFields == null) {
        throw ContentFailure(
          '$typePath: unknown cell type "$typeName"',
          code: 'invalid_value',
        );
      }
      rejectUnknownJsonFields(map, cellFields, cellPath);
      final rowPath = jsonChildPath(cellPath, 'row');
      final row = readJsonInteger(map, 'row', cellPath);
      if (row < 0 || row >= rows) {
        throw ContentFailure(
          '$rowPath: must be between 0 and ${rows - 1}',
          code: 'invalid_value',
        );
      }
      final colPath = jsonChildPath(cellPath, 'col');
      final col = readJsonInteger(map, 'col', cellPath);
      if (col < 0 || col >= cols) {
        throw ContentFailure(
          '$colPath: must be between 0 and ${cols - 1}',
          code: 'invalid_value',
        );
      }
      if (!seenCoordinates.add((row, col))) {
        throw ContentFailure(
          '$cellPath: duplicate cell coordinate ($row, $col)',
          code: 'invalid_value',
        );
      }
      final cell = _decodeCell(cellPath, map, typeName, row, col);
      if (cell.isSource) {
        sourceCount++;
      }
      if (cell.isTarget) {
        targetCount++;
      }
      cells.add(cell);
    }
    if (sourceCount != 1) {
      throw ContentFailure(
        '$cellsPath: must declare exactly one source cell',
        code: 'invalid_value',
      );
    }
    if (targetCount != 1) {
      throw ContentFailure(
        '$cellsPath: must declare exactly one target cell',
        code: 'invalid_value',
      );
    }
    return cells;
  }

  CircuitCell _decodeCell(
    String cellPath,
    Map<String, Object?> map,
    String typeName,
    int row,
    int col,
  ) {
    try {
      switch (typeName) {
        case 'empty':
          return CircuitCell.empty(row: row, col: col);
        case 'obstacle':
          return CircuitCell.obstacle(row: row, col: col);
        case 'source':
          return CircuitCell.source(
            row: row,
            col: col,
            exits: _decodeSides(map, cellPath),
            baseSignal: readJsonInteger(map, 'baseSignal', cellPath),
          );
        case 'target':
          return CircuitCell.target(
            row: row,
            col: col,
            entries: _decodeSides(map, cellPath),
            targetSignal: readJsonInteger(map, 'targetSignal', cellPath),
          );
        case 'fixedPiece':
          final delta = map.containsKey('signalDelta')
              ? readJsonInteger(map, 'signalDelta', cellPath)
              : 0;
          return CircuitCell.fixedPiece(
            row: row,
            col: col,
            sides: _decodeSides(map, cellPath),
            signalDelta: delta,
          );
        default:
          throw ContentFailure(
            '${jsonChildPath(cellPath, 'type')}: unknown cell type "$typeName"',
            code: 'invalid_value',
          );
      }
    } on ArgumentError catch (error) {
      throw invalidJsonValue(cellPath, error);
    }
  }

  List<Direction> _decodeSides(Map<String, Object?> cell, String cellPath) {
    final sidesPath = jsonChildPath(cellPath, 'sides');
    final values = readJsonList(cell, 'sides', cellPath);
    if (values.isEmpty) {
      throw ContentFailure(
        '$sidesPath: must not be empty',
        code: 'invalid_value',
      );
    }
    final sides = <Direction>[];
    final seenNames = <String>{};
    for (var index = 0; index < values.length; index++) {
      final value = values[index];
      if (value is! String) {
        throw ContentFailure(
          '$sidesPath[$index]: expected a string',
          code: 'invalid_type',
        );
      }
      final direction = Direction.fromJsonName(value);
      if (direction == null) {
        throw ContentFailure(
          '$sidesPath[$index]: unknown direction "$value"',
          code: 'invalid_value',
        );
      }
      if (!seenNames.add(value)) {
        throw ContentFailure(
          '$sidesPath[$index]: duplicate direction "$value"',
          code: 'invalid_value',
        );
      }
      sides.add(direction);
    }
    return sides;
  }
}
