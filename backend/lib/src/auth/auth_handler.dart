import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../storage/backend_stores.dart';
import 'auth_context.dart';
import 'jwt_service.dart';

class AuthHandler {
  AuthHandler({required this.store, required this.jwt});

  final AuthStore store;
  final JwtService jwt;

  Router get router {
    final r = Router();
    r.post('/register', _register);
    r.post('/login', _login);
    r.post('/parental-consent', _parentalConsent);
    return r;
  }

  Future<Response> _register(Request request) async {
    final body = await _readJson(request);
    if (body == null) return _badRequest('invalid json');
    final username = body['username']?.toString().trim();
    final password = body['password']?.toString();
    if (username == null ||
        username.isEmpty ||
        password == null ||
        password.isEmpty) {
      return _badRequest('username and password required');
    }
    final existing = await store.findByUsername(username);
    if (existing != null) {
      return Response(
        409,
        body: jsonEncode({'error': 'username_taken'}),
        headers: {'content-type': 'application/json'},
      );
    }
    final isChild = body['isChildAccount'] == true;
    final parentEmail = body['parentEmail']?.toString();
    final consent = body['parentalConsentGranted'] == true;
    final salt = newSalt();
    final hash = _hash(password, salt);
    final user = UserRecord(
      id: newId(),
      username: username,
      passwordHash: hash,
      salt: salt,
      isChildAccount: isChild,
      parentEmail: parentEmail,
      parentalConsentGranted: consent,
    );
    await store.save(user);
    final token = jwt.sign({
      'sub': user.id,
      'username': user.username,
      'isChild': user.isChildAccount,
    });
    return Response(
      201,
      body: jsonEncode({
        'token': token,
        'userId': user.id,
        'username': user.username,
        'isChildAccount': user.isChildAccount,
        'parentalConsentGranted': user.parentalConsentGranted,
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _login(Request request) async {
    final body = await _readJson(request);
    if (body == null) return _badRequest('invalid json');
    final username = body['username']?.toString();
    final password = body['password']?.toString();
    if (username == null || password == null) {
      return _badRequest('username and password required');
    }
    final user = await store.findByUsername(username);
    if (user == null) {
      return Response(
        401,
        body: jsonEncode({'error': 'invalid_credentials'}),
        headers: {'content-type': 'application/json'},
      );
    }
    if (_hash(password, user.salt) != user.passwordHash) {
      return Response(
        401,
        body: jsonEncode({'error': 'invalid_credentials'}),
        headers: {'content-type': 'application/json'},
      );
    }
    final token = jwt.sign({
      'sub': user.id,
      'username': user.username,
      'isChild': user.isChildAccount,
    });
    return Response.ok(
      jsonEncode({
        'token': token,
        'userId': user.id,
        'username': user.username,
        'isChildAccount': user.isChildAccount,
        'parentalConsentGranted': user.parentalConsentGranted,
      }),
      headers: {'content-type': 'application/json'},
    );
  }

  Future<Response> _parentalConsent(Request request) async {
    final userId = authenticatedUserId(request, jwt);
    if (userId == null) {
      return Response(
        401,
        body: jsonEncode({'error': 'unauthorized'}),
        headers: {'content-type': 'application/json'},
      );
    }
    final body = await _readJson(request);
    if (body == null) return _badRequest('invalid json');
    final granted = body['granted'] == true;
    final user = await store.findById(userId);
    if (user == null) {
      return Response(
        404,
        body: jsonEncode({'error': 'not_found'}),
        headers: {'content-type': 'application/json'},
      );
    }
    if (!user.isChildAccount) {
      return Response(
        400,
        body: jsonEncode({'error': 'not_child_account'}),
        headers: {'content-type': 'application/json'},
      );
    }
    user.parentalConsentGranted = granted;
    await store.save(user);
    return Response.ok(
      jsonEncode({
        'userId': user.id,
        'parentalConsentGranted': user.parentalConsentGranted,
      }),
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

  String _hash(String password, String salt) {
    final bytes = utf8.encode('$salt:$password');
    return sha256.convert(bytes).toString();
  }
}
