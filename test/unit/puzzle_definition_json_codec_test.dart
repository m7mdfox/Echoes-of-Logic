import 'dart:convert';

import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/data/serialization/puzzle_definition_json_codec.dart';
import 'package:echoes_of_logic/features/puzzles/domain/circuit_piece_type.dart';
import 'package:echoes_of_logic/features/puzzles/domain/direction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const codec = PuzzleDefinitionJsonCodec();

  Map<String, Object?> baseJson() => <String, Object?>{
    'schemaVersion': 2,
    'puzzles': <Object?>[
      <String, Object?>{
        'id': 'p',
        'title': 'Puzzle',
        'description': 'Route the circuit',
        'grid': <String, Object?>{'rows': 2, 'cols': 3},
        'inventory': <Object?>[
          <String, Object?>{'type': 'straight', 'quantity': 1},
          <String, Object?>{'type': 'corner', 'quantity': 2},
        ],
        'cells': <Object?>[
          <String, Object?>{
            'row': 0,
            'col': 0,
            'type': 'source',
            'sides': <Object?>['east'],
            'baseSignal': 2,
          },
          <String, Object?>{
            'row': 0,
            'col': 1,
            'type': 'fixedPiece',
            'sides': <Object?>['west', 'east'],
            'signalDelta': 1,
          },
          <String, Object?>{
            'row': 0,
            'col': 2,
            'type': 'target',
            'sides': <Object?>['west'],
            'targetSignal': 3,
          },
          <String, Object?>{'row': 1, 'col': 1, 'type': 'obstacle'},
          <String, Object?>{'row': 1, 'col': 0, 'type': 'empty'},
        ],
      },
    ],
  };

  Map<String, Object?> firstPuzzle(Map<String, Object?> json) =>
      (json['puzzles'] as List<Object?>).first as Map<String, Object?>;

  List<Object?> cellsOf(Map<String, Object?> json) =>
      firstPuzzle(json)['cells'] as List<Object?>;

  List<Object?> inventoryOf(Map<String, Object?> json) =>
      firstPuzzle(json)['inventory'] as List<Object?>;

  ContentFailure decodeFailure(String source) {
    try {
      codec.decode(source);
    } on ContentFailure catch (failure) {
      return failure;
    }
    fail('Expected a ContentFailure');
  }

  void expectFailure(String source, String code, String path) {
    final failure = decodeFailure(source);
    expect(failure.code, code);
    expect(failure.message, startsWith('$path:'));
  }

  test('decodes a valid schema v2 puzzle', () {
    final puzzles = codec.decode(jsonEncode(baseJson()));
    expect(puzzles, hasLength(1));
    final puzzle = puzzles.single;
    expect(puzzle.id, 'p');
    expect(puzzle.title, 'Puzzle');
    expect(puzzle.description, 'Route the circuit');
    expect(puzzle.rows, 2);
    expect(puzzle.cols, 3);
    expect(puzzle.inventory[CircuitPieceType.straight], 1);
    expect(puzzle.inventory[CircuitPieceType.corner], 2);
    expect(puzzle.cells, hasLength(5));

    final source = puzzle.sourceCell;
    expect(source.row, 0);
    expect(source.col, 0);
    expect(source.sides, <Direction>{Direction.east});
    expect(source.baseSignal, 2);

    final target = puzzle.targetCell;
    expect(target.row, 0);
    expect(target.col, 2);
    expect(target.targetSignal, 3);

    final fixed = puzzle.cellAt(0, 1)!;
    expect(fixed.isFixedPiece, isTrue);
    expect(fixed.signalDelta, 1);
    expect(puzzle.cellAt(1, 1)!.isObstacle, isTrue);
    expect(puzzle.cellAt(1, 0)!.isEmpty, isTrue);
    expect(puzzle.cellAt(1, 2), isNull);
  });

  test('defaults a fixed piece signalDelta to zero', () {
    final json = baseJson();
    final fixed = cellsOf(json)[1] as Map<String, Object?>;
    fixed.remove('signalDelta');
    final puzzle = codec.decode(jsonEncode(json)).single;
    expect(puzzle.cellAt(0, 1)!.signalDelta, 0);
  });

  test('rejects unknown fields at each level', () {
    expectFailure(
      jsonEncode(baseJson()..['extra'] = 1),
      'unknown_field',
      r'$.extra',
    );

    final puzzleJson = baseJson();
    firstPuzzle(puzzleJson)['extra'] = 1;
    expectFailure(
      jsonEncode(puzzleJson),
      'unknown_field',
      r'$.puzzles[0].extra',
    );

    final gridJson = baseJson();
    (firstPuzzle(gridJson)['grid'] as Map<String, Object?>)['extra'] = 1;
    expectFailure(
      jsonEncode(gridJson),
      'unknown_field',
      r'$.puzzles[0].grid.extra',
    );

    final inventoryJson = baseJson();
    (inventoryOf(inventoryJson)[0] as Map<String, Object?>)['extra'] = 1;
    expectFailure(
      jsonEncode(inventoryJson),
      'unknown_field',
      r'$.puzzles[0].inventory[0].extra',
    );

    final cellJson = baseJson();
    (cellsOf(cellJson)[3] as Map<String, Object?>)['sides'] = <Object?>['east'];
    expectFailure(
      jsonEncode(cellJson),
      'unknown_field',
      r'$.puzzles[0].cells[3].sides',
    );
  });

  test('rejects malformed JSON and schema versions other than v2', () {
    final malformed = decodeFailure('{bad');
    expect(malformed.code, 'malformed_json');
    expect(malformed.message, startsWith(r'$:'));

    expectFailure(
      jsonEncode(baseJson()..['schemaVersion'] = 1),
      'unsupported_schema_version',
      r'$.schemaVersion',
    );
  });

  test('rejects missing required fields', () {
    final noGrid = baseJson();
    firstPuzzle(noGrid).remove('grid');
    expectFailure(jsonEncode(noGrid), 'missing_field', r'$.puzzles[0].grid');

    final noRows = baseJson();
    (firstPuzzle(noRows)['grid'] as Map<String, Object?>).remove('rows');
    expectFailure(
      jsonEncode(noRows),
      'missing_field',
      r'$.puzzles[0].grid.rows',
    );

    final noBaseSignal = baseJson();
    (cellsOf(noBaseSignal)[0] as Map<String, Object?>).remove('baseSignal');
    expectFailure(
      jsonEncode(noBaseSignal),
      'missing_field',
      r'$.puzzles[0].cells[0].baseSignal',
    );

    final noSides = baseJson();
    (cellsOf(noSides)[2] as Map<String, Object?>).remove('sides');
    expectFailure(
      jsonEncode(noSides),
      'missing_field',
      r'$.puzzles[0].cells[2].sides',
    );
  });

  test('rejects invalid grid dimensions', () {
    final zeroRows = baseJson();
    (firstPuzzle(zeroRows)['grid'] as Map<String, Object?>)['rows'] = 0;
    expectFailure(
      jsonEncode(zeroRows),
      'invalid_value',
      r'$.puzzles[0].grid.rows',
    );

    final zeroCols = baseJson();
    (firstPuzzle(zeroCols)['grid'] as Map<String, Object?>)['cols'] = 0;
    expectFailure(
      jsonEncode(zeroCols),
      'invalid_value',
      r'$.puzzles[0].grid.cols',
    );
  });

  test('rejects missing, duplicate or unknown endpoints and cells', () {
    final noSource = baseJson();
    final sourceCell = cellsOf(noSource)[0] as Map<String, Object?>;
    sourceCell['type'] = 'obstacle';
    sourceCell.remove('sides');
    sourceCell.remove('baseSignal');
    expectFailure(jsonEncode(noSource), 'invalid_value', r'$.puzzles[0].cells');

    final noTarget = baseJson();
    final targetCell = cellsOf(noTarget)[2] as Map<String, Object?>;
    targetCell['type'] = 'obstacle';
    targetCell.remove('sides');
    targetCell.remove('targetSignal');
    expectFailure(jsonEncode(noTarget), 'invalid_value', r'$.puzzles[0].cells');

    final duplicateSource = baseJson();
    cellsOf(duplicateSource).add(<String, Object?>{
      'row': 1,
      'col': 2,
      'type': 'source',
      'sides': <Object?>['east'],
      'baseSignal': 2,
    });
    expectFailure(
      jsonEncode(duplicateSource),
      'invalid_value',
      r'$.puzzles[0].cells',
    );

    final unknownCellType = baseJson();
    (cellsOf(unknownCellType)[3] as Map<String, Object?>)['type'] = 'portal';
    expectFailure(
      jsonEncode(unknownCellType),
      'invalid_value',
      r'$.puzzles[0].cells[3].type',
    );
  });

  test('rejects out-of-bounds and duplicate cell coordinates', () {
    final outOfBoundsRow = baseJson();
    (cellsOf(outOfBoundsRow)[3] as Map<String, Object?>)['row'] = 2;
    expectFailure(
      jsonEncode(outOfBoundsRow),
      'invalid_value',
      r'$.puzzles[0].cells[3].row',
    );

    final negativeCol = baseJson();
    (cellsOf(negativeCol)[3] as Map<String, Object?>)['col'] = -1;
    expectFailure(
      jsonEncode(negativeCol),
      'invalid_value',
      r'$.puzzles[0].cells[3].col',
    );

    final duplicate = baseJson();
    (cellsOf(duplicate)[3] as Map<String, Object?>)
      ..['row'] = 0
      ..['col'] = 1;
    expectFailure(
      jsonEncode(duplicate),
      'invalid_value',
      r'$.puzzles[0].cells[3]',
    );
  });

  test('rejects invalid directions on sides', () {
    final unknownDirection = baseJson();
    (cellsOf(unknownDirection)[0] as Map<String, Object?>)['sides'] = <Object?>[
      'up',
    ];
    expectFailure(
      jsonEncode(unknownDirection),
      'invalid_value',
      r'$.puzzles[0].cells[0].sides[0]',
    );

    final duplicateDirection = baseJson();
    (cellsOf(duplicateDirection)[1] as Map<String, Object?>)['sides'] =
        <Object?>['west', 'west'];
    expectFailure(
      jsonEncode(duplicateDirection),
      'invalid_value',
      r'$.puzzles[0].cells[1].sides[1]',
    );

    final emptySides = baseJson();
    (cellsOf(emptySides)[2] as Map<String, Object?>)['sides'] = <Object?>[];
    expectFailure(
      jsonEncode(emptySides),
      'invalid_value',
      r'$.puzzles[0].cells[2].sides',
    );
  });

  test('rejects invalid inventory entries', () {
    final unknownType = baseJson();
    (inventoryOf(unknownType)[0] as Map<String, Object?>)['type'] = 'diagonal';
    expectFailure(
      jsonEncode(unknownType),
      'invalid_value',
      r'$.puzzles[0].inventory[0].type',
    );

    final duplicateType = baseJson();
    inventoryOf(
      duplicateType,
    ).add(<String, Object?>{'type': 'straight', 'quantity': 1});
    expectFailure(
      jsonEncode(duplicateType),
      'invalid_value',
      r'$.puzzles[0].inventory[2].type',
    );

    final zeroQuantity = baseJson();
    (inventoryOf(zeroQuantity)[1] as Map<String, Object?>)['quantity'] = 0;
    expectFailure(
      jsonEncode(zeroQuantity),
      'invalid_value',
      r'$.puzzles[0].inventory[1].quantity',
    );
  });
}
