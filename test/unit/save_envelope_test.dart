import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/save/domain/game_save_snapshot.dart';
import 'package:echoes_of_logic/features/save/domain/save_item_entry.dart';
import 'package:echoes_of_logic/features/save/domain/save_quest_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  GameSaveSnapshot snapshot() => GameSaveSnapshot(
    schemaVersion: 6,
    slotId: 'primary',
    regionId: 'pathmere_village_1',
    playerX: 12.5,
    playerY: -3,
    inventoryItems: <SaveItemEntry>[SaveItemEntry(itemId: 'herb', quantity: 2)],
    quests: <SaveQuestEntry>[
      SaveQuestEntry(questId: 'q1', status: 'completed', stepIndex: 1),
    ],
    defeatedEnemyIds: const <String>['village_2_far_left_boss'],
    solvedPuzzleIds: const <String>['pathmere_navigation_station', 'routing'],
    updatedAtUtc: DateTime.utc(2026, 12, 7, 12, 0),
  );

  test('round-trips encode/decode', () {
    final envelope = SaveEnvelopeCodec.encode(snapshot(), key: 'secret');
    final decoded = SaveEnvelopeCodec.decodeAndVerify(envelope, key: 'secret');
    expect(decoded, snapshot());
  });

  test(
    'legacy payload defaults missing defeated enemies and puzzles to empty',
    () {
      const key = 'secret';
      final payload = <String, dynamic>{
        'schemaVersion': 4,
        'slotId': 'primary',
        'regionId': 'pathmere_village_1',
        'playerX': 1.0,
        'playerY': 2.0,
        'updatedAtUtc': DateTime.utc(2026, 12, 7, 12).toIso8601String(),
        'inventoryItems': <dynamic>[],
        'quests': <dynamic>[],
      };
      final keyBytes = utf8.encode(key);
      final plainBytes = utf8.encode(jsonEncode(payload));
      final cipherBytes = List<int>.generate(
        plainBytes.length,
        (index) => plainBytes[index] ^ keyBytes[index % keyBytes.length],
      );
      final encoded = base64Encode(cipherBytes);
      final envelope = SaveEnvelope(
        slotId: 'primary',
        regionId: 'pathmere_village_1',
        schemaVersion: 4,
        updatedAtUtc: DateTime.utc(2026, 12, 7, 12),
        encryptedPayload: encoded,
        checksumSha256: sha256.convert(utf8.encode(encoded)).toString(),
      );

      final decoded = SaveEnvelopeCodec.decodeAndVerify(envelope, key: key);
      expect(decoded.defeatedEnemyIds, isEmpty);
      expect(decoded.solvedPuzzleIds, isEmpty);
    },
  );

  test('checksum is deterministic', () {
    final a = SaveEnvelopeCodec.encode(snapshot(), key: 'secret');
    final b = SaveEnvelopeCodec.encode(snapshot(), key: 'secret');
    expect(a.checksumSha256, b.checksumSha256);
    expect(a.encryptedPayload, b.encryptedPayload);
  });

  test('tampered payload throws ValidationFailure', () {
    final envelope = SaveEnvelopeCodec.encode(snapshot(), key: 'secret');
    final tampered = SaveEnvelope(
      slotId: envelope.slotId,
      regionId: envelope.regionId,
      schemaVersion: envelope.schemaVersion,
      updatedAtUtc: envelope.updatedAtUtc,
      encryptedPayload: envelope.encryptedPayload,
      checksumSha256: '0' * 64,
    );
    expect(
      () => SaveEnvelopeCodec.decodeAndVerify(tampered, key: 'secret'),
      throwsA(isA<ValidationFailure>()),
    );
  });
}
