import 'dart:convert';
import 'dart:io';

import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/online/data/http_online_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('register parses session', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'token': 'tok',
          'userId': 'u1',
          'username': 'alice',
          'isChildAccount': false,
          'parentalConsentGranted': false,
        }),
        201,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    final session = await repo.register(username: 'alice', password: 'pw');
    expect(session.token, 'tok');
    expect(session.userId, 'u1');
  });

  test('parental consent 403 maps to ValidationFailure', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{'error': 'parental_consent_required'}),
        403,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    expect(
      () => repo.updateParentalConsent(token: 'tok', granted: true),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('cloud save upload and fetch', () async {
    final client = MockClient((request) async {
      if (request.method == 'PUT') {
        return http.Response(
          jsonEncode(<String, dynamic>{'status': 'ok', 'slotId': 'slot_1'}),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode(<String, dynamic>{
          'encryptedPayload': 'abc',
          'checksumSha256': 'def',
          'schemaVersion': 3,
          'regionId': 'pathmere_village_1',
          'updatedAtUtc': '2026-12-07T00:00:00.000Z',
        }),
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    await repo.uploadCloudSave(
      token: 'tok',
      envelope: SaveEnvelope(
        slotId: 'slot_1',
        regionId: 'pathmere_village_1',
        schemaVersion: 4,
        updatedAtUtc: DateTime.utc(2026, 12, 7),
        encryptedPayload: 'abc',
        checksumSha256: 'def',
      ),
    );
    final record = await repo.fetchCloudSave(token: 'tok', slotId: 'slot_1');
    expect(record.encryptedPayload, 'abc');
  });

  test('422 maps to ValidationFailure', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{'error': 'checksum_mismatch'}),
        422,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    expect(
      () => repo.fetchCloudSave(token: 'tok', slotId: 'slot_1'),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test('community post submission', () async {
    final client = MockClient((request) async {
      return http.Response(
        jsonEncode(<String, dynamic>{
          'id': 'p1',
          'authorUsername': 'alice',
          'regionId': 'pathmere_village_1',
          'title': 'tip',
          'body': 'body',
          'createdAt': '2026-12-07T00:00:00.000Z',
          'status': 'approved',
        }),
        201,
        headers: <String, String>{'content-type': 'application/json'},
      );
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    final post = await repo.submitCommunityPost(
      token: 'tok',
      regionId: 'pathmere_village_1',
      title: 'tip',
      body: 'body',
    );
    expect(post.id, 'p1');
  });

  test('connection failure maps to friendly NetworkFailure', () async {
    final client = MockClient((request) async {
      throw const SocketException('Connection refused');
    });
    final repo = HttpOnlineRepository(
      baseUrl: 'http://localhost',
      client: client,
    );
    expect(
      () => repo.register(username: 'alice', password: 'pw'),
      throwsA(
        isA<NetworkFailure>().having(
          (failure) => failure.message,
          'message',
          'Cloud server unreachable. Your saves and drafts stay safely queued offline and will sync automatically when connected.',
        ),
      ),
    );
  });
}
