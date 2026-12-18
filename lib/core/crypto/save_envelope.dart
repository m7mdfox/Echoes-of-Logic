import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../core/errors/app_failure.dart';
import '../../features/save/domain/game_save_snapshot.dart';
import '../../features/save/domain/save_item_entry.dart';
import '../../features/save/domain/save_quest_entry.dart';

/// Transport envelope for a cloud save.
final class SaveEnvelope {
  const SaveEnvelope({
    required this.slotId,
    required this.regionId,
    required this.schemaVersion,
    required this.updatedAtUtc,
    required this.encryptedPayload,
    required this.checksumSha256,
  });

  final String slotId;
  final String regionId;
  final int schemaVersion;
  final DateTime updatedAtUtc;
  final String encryptedPayload;
  final String checksumSha256;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'slotId': slotId,
    'regionId': regionId,
    'schemaVersion': schemaVersion,
    'updatedAtUtc': updatedAtUtc.toUtc().toIso8601String(),
    'encryptedPayload': encryptedPayload,
    'checksumSha256': checksumSha256,
  };

  factory SaveEnvelope.fromJson(Map<String, dynamic> json) {
    return SaveEnvelope(
      slotId: json['slotId'] as String,
      regionId: json['regionId'] as String,
      schemaVersion: (json['schemaVersion'] as num).toInt(),
      updatedAtUtc: DateTime.parse(json['updatedAtUtc'] as String).toUtc(),
      encryptedPayload: json['encryptedPayload'] as String,
      checksumSha256: json['checksumSha256'] as String,
    );
  }
}

/// Serialises and verifies [GameSaveSnapshot] payloads.
abstract final class SaveEnvelopeCodec {
  /// Default obfuscation key used by the client. Override in tests via [encode].
  static const String defaultEncryptionKey = 'echoes-of-logic-save-key';

  /// Encodes [snapshot] into a [SaveEnvelope].
  static SaveEnvelope encode(GameSaveSnapshot snapshot, {required String key}) {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'must not be empty');
    }
    final payload = <String, dynamic>{
      'schemaVersion': snapshot.schemaVersion,
      'slotId': snapshot.slotId,
      'regionId': snapshot.regionId,
      'playerX': snapshot.playerX,
      'playerY': snapshot.playerY,
      'updatedAtUtc': snapshot.updatedAtUtc.toUtc().toIso8601String(),
      'inventoryItems': <Map<String, dynamic>>[
        for (final item in snapshot.inventoryItems)
          <String, dynamic>{'id': item.itemId, 'quantity': item.quantity},
      ],
      'quests': <Map<String, dynamic>>[
        for (final quest in snapshot.quests)
          <String, dynamic>{
            'id': quest.questId,
            'status': quest.status,
            'stepIndex': quest.stepIndex,
          },
      ],
      'defeatedEnemyIds': snapshot.defeatedEnemyIds,
      'coins': snapshot.coins,
      'collectedPickupIds': snapshot.collectedPickupIds,
      'solvedPuzzleIds': snapshot.solvedPuzzleIds,
    };
    final plainBytes = utf8.encode(jsonEncode(payload));
    final keyBytes = utf8.encode(key);
    final cipherBytes = List<int>.generate(
      plainBytes.length,
      (index) => plainBytes[index] ^ keyBytes[index % keyBytes.length],
    );
    final encodedPayload = base64Encode(cipherBytes);
    final checksum = sha256.convert(utf8.encode(encodedPayload)).toString();
    return SaveEnvelope(
      slotId: snapshot.slotId,
      regionId: snapshot.regionId,
      schemaVersion: snapshot.schemaVersion,
      updatedAtUtc: snapshot.updatedAtUtc,
      encryptedPayload: encodedPayload,
      checksumSha256: checksum,
    );
  }

  /// Verifies the checksum, then decodes back to a [GameSaveSnapshot].
  static GameSaveSnapshot decodeAndVerify(
    SaveEnvelope envelope, {
    required String key,
  }) {
    if (key.isEmpty) {
      throw ArgumentError.value(key, 'key', 'must not be empty');
    }
    final computed = sha256
        .convert(utf8.encode(envelope.encryptedPayload))
        .toString();
    if (computed != envelope.checksumSha256) {
      throw const ValidationFailure(
        'Cloud save checksum mismatch.',
        code: 'checksum_mismatch',
      );
    }
    final cipherBytes = base64Decode(envelope.encryptedPayload);
    final keyBytes = utf8.encode(key);
    final plainBytes = List<int>.generate(
      cipherBytes.length,
      (index) => cipherBytes[index] ^ keyBytes[index % keyBytes.length],
    );
    final json = jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
    final items =
        (json['inventoryItems'] as List<dynamic>? ?? const <dynamic>[])
            .map(
              (entry) => SaveItemEntry(
                itemId: (entry as Map<String, dynamic>)['id'] as String,
                quantity: ((entry)['quantity'] as num).toInt(),
              ),
            )
            .toList(growable: false);
    final quests = (json['quests'] as List<dynamic>? ?? const <dynamic>[])
        .map(
          (entry) => SaveQuestEntry(
            questId: (entry as Map<String, dynamic>)['id'] as String,
            status: (entry)['status'] as String,
            stepIndex: ((entry)['stepIndex'] as num).toInt(),
          ),
        )
        .toList(growable: false);
    final defeatedEnemyIds =
        (json['defeatedEnemyIds'] as List<dynamic>? ?? const <dynamic>[])
            .map((entry) => entry as String)
            .toList(growable: false);
    final collectedPickupIds =
        (json['collectedPickupIds'] as List<dynamic>? ?? const <dynamic>[])
            .map((entry) => entry as String)
            .toList(growable: false);
    final solvedPuzzleIds =
        (json['solvedPuzzleIds'] as List<dynamic>? ?? const <dynamic>[])
            .map((entry) => entry as String)
            .toList(growable: false);
    return GameSaveSnapshot(
      schemaVersion: (json['schemaVersion'] as num).toInt(),
      slotId: json['slotId'] as String,
      regionId: json['regionId'] as String,
      playerX: (json['playerX'] as num).toDouble(),
      playerY: (json['playerY'] as num).toDouble(),
      inventoryItems: items,
      quests: quests,
      defeatedEnemyIds: defeatedEnemyIds,
      coins: (json['coins'] as num?)?.toInt() ?? 30,
      collectedPickupIds: collectedPickupIds,
      solvedPuzzleIds: solvedPuzzleIds,
      updatedAtUtc: DateTime.parse(json['updatedAtUtc'] as String).toUtc(),
    );
  }
}
