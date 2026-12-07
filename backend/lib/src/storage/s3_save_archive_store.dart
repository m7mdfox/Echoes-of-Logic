import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'backend_stores.dart' show CloudSaveRecord, SaveArchiveStore;

/// AWS Signature Version 4 helper.
class SigV4 {
  SigV4({
    required this.accessKeyId,
    required this.secretAccessKey,
    this.sessionToken,
  });

  final String accessKeyId;
  final String secretAccessKey;
  final String? sessionToken;

  static String hmacSha256Hex(String key, String data) =>
      Hmac(sha256, utf8.encode(key)).convert(utf8.encode(data)).toString();

  static List<int> hmacSha256Bytes(List<int> key, List<int> data) =>
      Hmac(sha256, key).convert(data).bytes;

  static String sha256Hex(List<int> data) => sha256.convert(data).toString();

  static String canonicalRequest({
    required String method,
    required String canonicalUri,
    required String canonicalQueryString,
    required Map<String, String> canonicalHeaders,
    required String signedHeaders,
    required String payloadHash,
  }) {
    final headers = canonicalHeaders.entries
        .map((e) => '${e.key}:${e.value}')
        .join('\n');
    return '$method\n'
        '$canonicalUri\n'
        '$canonicalQueryString\n'
        '$headers\n'
        '\n'
        '$signedHeaders\n'
        '$payloadHash';
  }

  Map<String, String> sign({
    required String method,
    required Uri uri,
    required Map<String, String> headers,
    required List<int> payload,
    required String region,
    required String service,
    required DateTime now,
  }) {
    final amzDate = _amzDate(now);
    final dateStamp = amzDate.substring(0, 8);
    final payloadHash = sha256Hex(payload);

    final allHeaders = Map<String, String>.from(headers);
    allHeaders['host'] = uri.host;
    allHeaders['x-amz-date'] = amzDate;
    allHeaders['x-amz-content-sha256'] = payloadHash;
    if (sessionToken != null && sessionToken!.isNotEmpty) {
      allHeaders['x-amz-security-token'] = sessionToken!;
    }

    final canonicalHeaders = <String, String>{};
    for (final entry in allHeaders.entries) {
      canonicalHeaders[entry.key.toLowerCase()] = entry.value.trim();
    }
    final sortedKeys = canonicalHeaders.keys.toList()..sort();
    final signedHeaders = sortedKeys.join(';');
    final uriPath = uri.path.isEmpty ? '/' : uri.path;
    final canonical = canonicalRequest(
      method: method,
      canonicalUri: uriPath,
      canonicalQueryString: uri.query,
      canonicalHeaders: Map.fromEntries(
        sortedKeys.map((k) => MapEntry(k, canonicalHeaders[k]!)),
      ),
      signedHeaders: signedHeaders,
      payloadHash: payloadHash,
    );

    final scope = '$dateStamp/$region/$service/aws4_request';
    final stringToSign =
        'AWS4-HMAC-SHA256\n'
        '$amzDate\n'
        '$scope\n'
        '${sha256Hex(utf8.encode(canonical))}';

    final kDate = hmacSha256Bytes(
      utf8.encode('AWS4$secretAccessKey'),
      utf8.encode(dateStamp),
    );
    final kRegion = hmacSha256Bytes(kDate, utf8.encode(region));
    final kService = hmacSha256Bytes(kRegion, utf8.encode(service));
    final kSigning = hmacSha256Bytes(kService, utf8.encode('aws4_request'));
    final signature = Hmac(
      sha256,
      kSigning,
    ).convert(utf8.encode(stringToSign)).toString();

    final authorization =
        'AWS4-HMAC-SHA256 Credential=$accessKeyId/$scope, '
        'SignedHeaders=$signedHeaders, Signature=$signature';

    final result = Map<String, String>.from(allHeaders);
    result['authorization'] = authorization;
    return result;
  }

  String _amzDate(DateTime now) {
    final utc = now.toUtc();
    return '${utc.year.toString().padLeft(4, '0')}'
        '${utc.month.toString().padLeft(2, '0')}'
        '${utc.day.toString().padLeft(2, '0')}T'
        '${utc.hour.toString().padLeft(2, '0')}'
        '${utc.minute.toString().padLeft(2, '0')}'
        '${utc.second.toString().padLeft(2, '0')}Z';
  }
}

/// S3-backed [SaveArchiveStore].
class S3SaveArchiveStore implements SaveArchiveStore {
  S3SaveArchiveStore({
    required this.bucket,
    required this.region,
    this.endpoint,
    required String accessKeyId,
    required String secretAccessKey,
    String? sessionToken,
    http.Client? client,
  }) : _signer = SigV4(
         accessKeyId: accessKeyId,
         secretAccessKey: secretAccessKey,
         sessionToken: sessionToken,
       ),
       _client = client ?? http.Client();

  final String bucket;
  final String region;
  final String? endpoint;
  final SigV4 _signer;
  final http.Client _client;

  Uri _objectUri(String key) {
    if (endpoint != null && endpoint!.isNotEmpty) {
      final base = endpoint!.endsWith('/')
          ? endpoint!.substring(0, endpoint!.length - 1)
          : endpoint!;
      return Uri.parse('$base/$bucket/$key');
    }
    return Uri.parse('https://$bucket.s3.$region.amazonaws.com/$key');
  }

  @override
  Future<void> put(String userId, String slotId, CloudSaveRecord record) async {
    final latestUri = _objectUri('$userId/$slotId/latest.json');
    final previousUri = _objectUri('$userId/$slotId/previous.json');

    final existing = await getLatest(userId, slotId);
    if (existing != null) {
      await _putObject(previousUri, jsonEncode(existing.toJson()));
    }
    await _putObject(latestUri, jsonEncode(record.toJson()));
  }

  @override
  Future<CloudSaveRecord?> getLatest(String userId, String slotId) =>
      _getObject(_objectUri('$userId/$slotId/latest.json'));

  @override
  Future<CloudSaveRecord?> getPrevious(String userId, String slotId) =>
      _getObject(_objectUri('$userId/$slotId/previous.json'));

  Future<void> _putObject(Uri uri, String body) async {
    final bytes = utf8.encode(body);
    final headers = _signer.sign(
      method: 'PUT',
      uri: uri,
      headers: {'content-type': 'application/json'},
      payload: bytes,
      region: region,
      service: 's3',
      now: DateTime.now().toUtc(),
    );
    final response = await _client.put(uri, headers: headers, body: bytes);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('S3 PUT failed: ${response.statusCode} ${response.body}');
    }
  }

  Future<CloudSaveRecord?> _getObject(Uri uri) async {
    final headers = _signer.sign(
      method: 'GET',
      uri: uri,
      headers: const <String, String>{},
      payload: const <int>[],
      region: region,
      service: 's3',
      now: DateTime.now().toUtc(),
    );
    final response = await _client.get(uri, headers: headers);
    if (response.statusCode == 404) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('S3 GET failed: ${response.statusCode} ${response.body}');
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return CloudSaveRecord(
      encryptedPayload: json['encryptedPayload'] as String,
      checksumSha256: json['checksumSha256'] as String,
      schemaVersion: json['schemaVersion'] as int,
      regionId: json['regionId'] as String,
      updatedAtUtc: json['updatedAtUtc'] as String,
    );
  }
}
