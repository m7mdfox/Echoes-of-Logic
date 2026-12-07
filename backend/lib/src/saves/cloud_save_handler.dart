import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../auth/auth_context.dart';
import '../auth/jwt_service.dart';
import '../storage/backend_stores.dart';

class CloudSaveHandler {
  CloudSaveHandler({
    required this.store,
    required this.authStore,
    required this.jwt,
  });

  final SaveArchiveStore store;
  final AuthStore authStore;
  final JwtService jwt;

  Router get router {
    final r = Router();
    r.put('/<slotId>', _put);
    r.get('/<slotId>', _get);
    return r;
  }

  Future<Response> _put(Request request, String slotId) async {
    final gate = await parentalConsentGate(request, jwt, authStore);
    if (gate != null) return gate;

    final userId = authenticatedUserId(request, jwt)!;
    final body = await _readJson(request);
    if (body == null) {
      return _badRequest('invalid json');
    }
    final encryptedPayload = body['encryptedPayload']?.toString();
    final checksum = body['checksumSha256']?.toString();
    final schemaVersion = body['schemaVersion'];
    final regionId = body['regionId']?.toString();
    final updatedAtUtc = body['updatedAtUtc']?.toString();

    if (encryptedPayload == null ||
        checksum == null ||
        schemaVersion is! int ||
        regionId == null ||
        updatedAtUtc == null) {
      return _badRequest('missing fields');
    }

    final computed = sha256.convert(utf8.encode(encryptedPayload)).toString();
    if (computed != checksum) {
      return Response(
        422,
        body: jsonEncode({'error': 'checksum_mismatch'}),
        headers: {'content-type': 'application/json'},
      );
    }

    final record = CloudSaveRecord(
      encryptedPayload: encryptedPayload,
      checksumSha256: checksum,
      schemaVersion: schemaVersion,
      regionId: regionId,
      updatedAtUtc: updatedAtUtc,
    );
    await store.put(userId, slotId, record);

    return Response.ok(
      jsonEncode({'status': 'ok', 'slotId': slotId}),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _get(Request request, String slotId) async {
    final gate = await parentalConsentGate(request, jwt, authStore);
    if (gate != null) return gate;

    final userId = authenticatedUserId(request, jwt)!;
    final fallback = request.url.queryParameters['fallback'];

    CloudSaveRecord? record;
    if (fallback == 'previous') {
      record = await store.getPrevious(userId, slotId);
    } else {
      record = await store.getLatest(userId, slotId);
      // If latest fails checksum verification, fall back to previous.
      if (record != null) {
        final computed = sha256
            .convert(utf8.encode(record.encryptedPayload))
            .toString();
        if (computed != record.checksumSha256) {
          record = await store.getPrevious(userId, slotId);
        }
      }
    }

    if (record == null) {
      return Response(
        404,
        body: jsonEncode({'error': 'not_found'}),
        headers: {'content-type': 'application/json'},
      );
    }

    return Response.ok(
      jsonEncode(record.toJson()),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Map<String, dynamic>?> _readJson(Request request) async {
    try {
      final text = await request.readAsString();
      if (text.trim().isEmpty) return null;
      final decoded = jsonDecode(text);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  Response _badRequest(String msg) => Response(
    400,
    body: jsonEncode({'error': msg}),
    headers: {'content-type': 'application/json'},
  );
}
