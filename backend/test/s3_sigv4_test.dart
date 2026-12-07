import 'package:echoes_backend/src/storage/backend_stores.dart';
import 'package:echoes_backend/src/storage/s3_save_archive_store.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  test('SigV4 canonical request is built deterministically', () {
    final canonical = SigV4.canonicalRequest(
      method: 'PUT',
      canonicalUri: '/bucket/key',
      canonicalQueryString: '',
      canonicalHeaders: const {
        'host': 'example.com',
        'x-amz-date': '20260101T000000Z',
      },
      signedHeaders: 'host;x-amz-date',
      payloadHash: 'payload-hash',
    );
    expect(canonical, contains('PUT'));
    expect(canonical, contains('host:example.com'));
    expect(canonical, endsWith('payload-hash'));
  });

  test('S3SaveArchiveStore rotates latest to previous', () async {
    final records = <String, String>{};
    final client = MockClient((request) async {
      if (request.method == 'GET') {
        final body = records[request.url.path];
        if (body == null) return http.Response('not found', 404);
        return http.Response(body, 200);
      }
      if (request.method == 'PUT') {
        records[request.url.path] = request.body;
        return http.Response('', 200);
      }
      return http.Response('bad', 400);
    });

    final store = S3SaveArchiveStore(
      bucket: 'bucket',
      region: 'us-east-1',
      endpoint: 'http://localhost:9000',
      accessKeyId: 'AKID',
      secretAccessKey: 'SECRET',
      client: client,
    );

    final first = CloudSaveRecord(
      encryptedPayload: 'first',
      checksumSha256: 'checksum-1',
      schemaVersion: 3,
      regionId: 'pathmere_village_1',
      updatedAtUtc: '2026-12-07T00:00:00.000Z',
    );
    await store.put('user-1', 'slot_1', first);

    final latestAfterFirst = await store.getLatest('user-1', 'slot_1');
    expect(latestAfterFirst?.encryptedPayload, 'first');

    final second = CloudSaveRecord(
      encryptedPayload: 'second',
      checksumSha256: 'checksum-2',
      schemaVersion: 3,
      regionId: 'pathmere_village_1',
      updatedAtUtc: '2026-12-07T00:00:01.000Z',
    );
    await store.put('user-1', 'slot_1', second);

    final latest = await store.getLatest('user-1', 'slot_1');
    final previous = await store.getPrevious('user-1', 'slot_1');
    expect(latest?.encryptedPayload, 'second');
    expect(previous?.encryptedPayload, 'first');
  });
}
