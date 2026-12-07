import 'dart:convert';
import 'dart:io';

import 'package:echoes_of_logic/core/constants/app_constants.dart';
import 'package:echoes_of_logic/core/crypto/save_envelope.dart';
import 'package:echoes_of_logic/core/errors/app_failure.dart';
import 'package:echoes_of_logic/features/online/domain/auth_session.dart';
import 'package:echoes_of_logic/features/online/domain/cloud_save_record.dart';
import 'package:echoes_of_logic/features/online/domain/community_post.dart';
import 'package:echoes_of_logic/features/online/domain/online_repository.dart';
import 'package:http/http.dart' as http;

final class HttpOnlineRepository implements OnlineRepository {
  HttpOnlineRepository({String? baseUrl, http.Client? client})
    : _baseUrl = (baseUrl ?? AppConstants.defaultBackendBaseUrl).replaceAll(
        RegExp(r'/+$'),
        '',
      ),
      _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$_baseUrl$path').replace(queryParameters: query);

  Map<String, String> _jsonHeaders({String? token}) => <String, String>{
    'content-type': 'application/json',
    if (token != null) 'authorization': 'Bearer $token',
  };

  @override
  Future<AuthSession> register({
    required String username,
    required String password,
    bool isChildAccount = false,
    String? parentEmail,
    bool parentalConsentGranted = false,
  }) async {
    final response = await _post(
      '/api/v1/auth/register',
      body: <String, dynamic>{
        'username': username,
        'password': password,
        'isChildAccount': isChildAccount,
        'parentEmail': parentEmail,
        'parentalConsentGranted': parentalConsentGranted,
      },
    );
    return _parseAuthSession(response);
  }

  @override
  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final response = await _post(
      '/api/v1/auth/login',
      body: <String, dynamic>{'username': username, 'password': password},
    );
    return _parseAuthSession(response);
  }

  @override
  Future<void> updateParentalConsent({
    required String token,
    required bool granted,
  }) async {
    final response = await _post(
      '/api/v1/auth/parental-consent',
      token: token,
      body: <String, dynamic>{'granted': granted},
    );
    _ensureSuccess(response, expected: <int>{200});
  }

  @override
  Future<void> uploadCloudSave({
    required String token,
    required SaveEnvelope envelope,
  }) async {
    final response = await _put(
      '/api/v1/saves/${envelope.slotId}',
      token: token,
      body: <String, dynamic>{
        'encryptedPayload': envelope.encryptedPayload,
        'checksumSha256': envelope.checksumSha256,
        'schemaVersion': envelope.schemaVersion,
        'regionId': envelope.regionId,
        'updatedAtUtc': envelope.updatedAtUtc.toUtc().toIso8601String(),
      },
    );
    _ensureSuccess(response, expected: <int>{200});
  }

  @override
  Future<CloudSaveRecord> fetchCloudSave({
    required String token,
    required String slotId,
    bool fallbackPrevious = false,
  }) async {
    final response = await _get(
      '/api/v1/saves/$slotId',
      token: token,
      query: fallbackPrevious ? <String, String>{'fallback': 'previous'} : null,
    );
    if (response.statusCode != 200) {
      _throwForStatus(response);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return CloudSaveRecord(
      slotId: slotId,
      regionId: json['regionId'] as String,
      schemaVersion: (json['schemaVersion'] as num).toInt(),
      updatedAtUtc: json['updatedAtUtc'] as String,
      encryptedPayload: json['encryptedPayload'] as String,
      checksumSha256: json['checksumSha256'] as String,
      isFallbackBackup: fallbackPrevious,
    );
  }

  @override
  Future<List<CommunityPost>> fetchCommunityPosts({String? regionId}) async {
    final response = await _get(
      '/api/v1/community/posts',
      query: regionId == null ? null : <String, String>{'regionId': regionId},
    );
    if (response.statusCode != 200) {
      _throwForStatus(response);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    final posts = json['posts'] as List<dynamic>? ?? const <dynamic>[];
    return posts
        .map((entry) {
          final map = entry as Map<String, dynamic>;
          return CommunityPost(
            id: map['id'] as String,
            authorUsername: map['authorUsername'] as String,
            regionId: map['regionId'] as String? ?? '',
            title: map['title'] as String,
            body: map['body'] as String,
            createdAtUtc: DateTime.parse(map['createdAt'] as String).toUtc(),
            moderationStatus: map['status'] as String? ?? 'approved',
          );
        })
        .toList(growable: false);
  }

  @override
  Future<CommunityPost> submitCommunityPost({
    required String token,
    required String regionId,
    required String title,
    required String body,
  }) async {
    final response = await _post(
      '/api/v1/community/posts',
      token: token,
      body: <String, dynamic>{
        'title': title,
        'body': body,
        'regionId': regionId,
      },
    );
    if (response.statusCode != 201) {
      _throwForStatus(response);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return CommunityPost(
      id: json['id'] as String,
      authorUsername: json['authorUsername'] as String? ?? '',
      regionId: json['regionId'] as String? ?? regionId,
      title: json['title'] as String,
      body: json['body'] as String,
      createdAtUtc: DateTime.parse(json['createdAt'] as String).toUtc(),
      moderationStatus: json['status'] as String? ?? 'approved',
    );
  }

  Future<http.Response> _get(
    String path, {
    String? token,
    Map<String, String>? query,
  }) async {
    try {
      return await _client.get(
        _uri(path, query),
        headers: _jsonHeaders(token: token),
      );
    } catch (error, stackTrace) {
      if (error is SocketException || error is http.ClientException) {
        throw NetworkFailure(
          'Cloud server unreachable. Your saves and drafts stay safely queued offline and will sync automatically when connected.',
          stackTrace: stackTrace,
        );
      }
      throw NetworkFailure(
        'Network request failed: $error',
        stackTrace: stackTrace,
      );
    }
  }

  Future<http.Response> _post(
    String path, {
    String? token,
    required Map<String, dynamic> body,
  }) async {
    try {
      return await _client.post(
        _uri(path),
        headers: _jsonHeaders(token: token),
        body: jsonEncode(body),
      );
    } catch (error, stackTrace) {
      if (error is SocketException || error is http.ClientException) {
        throw NetworkFailure(
          'Cloud server unreachable. Your saves and drafts stay safely queued offline and will sync automatically when connected.',
          stackTrace: stackTrace,
        );
      }
      throw NetworkFailure(
        'Network request failed: $error',
        stackTrace: stackTrace,
      );
    }
  }

  Future<http.Response> _put(
    String path, {
    String? token,
    required Map<String, dynamic> body,
  }) async {
    try {
      return await _client.put(
        _uri(path),
        headers: _jsonHeaders(token: token),
        body: jsonEncode(body),
      );
    } catch (error, stackTrace) {
      if (error is SocketException || error is http.ClientException) {
        throw NetworkFailure(
          'Cloud server unreachable. Your saves and drafts stay safely queued offline and will sync automatically when connected.',
          stackTrace: stackTrace,
        );
      }
      throw NetworkFailure(
        'Network request failed: $error',
        stackTrace: stackTrace,
      );
    }
  }

  AuthSession _parseAuthSession(http.Response response) {
    if (response.statusCode != 200 && response.statusCode != 201) {
      _throwForStatus(response);
    }
    final json = jsonDecode(response.body) as Map<String, dynamic>;
    return AuthSession(
      userId: json['userId'] as String,
      username: json['username'] as String,
      token: json['token'] as String,
      isChildAccount: json['isChildAccount'] as bool? ?? false,
      parentalConsentGranted: json['parentalConsentGranted'] as bool? ?? false,
    );
  }

  void _ensureSuccess(http.Response response, {required Set<int> expected}) {
    if (!expected.contains(response.statusCode)) {
      _throwForStatus(response);
    }
  }

  Never _throwForStatus(http.Response response) {
    Map<String, dynamic>? json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      json = null;
    }
    final code = json?['error'] as String?;
    final message =
        (json?['message'] as String?) ??
        json?['error']?.toString() ??
        'HTTP ${response.statusCode}';
    switch (response.statusCode) {
      case 401:
        throw ValidationFailure(message, code: code ?? 'unauthorized');
      case 403:
        throw ValidationFailure(message, code: code ?? 'forbidden');
      case 404:
        throw ValidationFailure(message, code: code ?? 'not_found');
      case 422:
        throw ValidationFailure(message, code: code);
      default:
        throw UnexpectedFailure(message, code: code);
    }
  }
}
