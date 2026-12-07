import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Minimal HMAC-SHA256 (HS256) JWT service.
class JwtService {
  JwtService(this.secret);

  final String secret;

  String sign(
    Map<String, dynamic> claims, {
    Duration ttl = const Duration(hours: 24),
  }) {
    final header = <String, dynamic>{'alg': 'HS256', 'typ': 'JWT'};
    final now = DateTime.now().toUtc();
    final payload = <String, dynamic>{
      ...claims,
      'iat': now.millisecondsSinceEpoch ~/ 1000,
      'exp': now.add(ttl).millisecondsSinceEpoch ~/ 1000,
    };
    final h = _b64UrlEncode(jsonEncode(header));
    final p = _b64UrlEncode(jsonEncode(payload));
    final sig = _sign('$h.$p');
    return '$h.$p.$sig';
  }

  Map<String, dynamic>? verify(String token) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    final expected = _sign('${parts[0]}.${parts[1]}');
    if (!_constEq(expected, parts[2])) return null;
    Map<String, dynamic> payload;
    try {
      payload =
          jsonDecode(utf8.decode(base64Url.decode(_pad(parts[1]))))
              as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
    final exp = payload['exp'];
    if (exp is int) {
      final now = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
      if (now > exp) return null;
    }
    return payload;
  }

  String _sign(String input) {
    final key = utf8.encode(secret);
    final bytes = utf8.encode(input);
    final hmac = Hmac(sha256, key);
    final digest = hmac.convert(bytes);
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  String _b64UrlEncode(String input) {
    return base64Url.encode(utf8.encode(input)).replaceAll('=', '');
  }

  String _pad(String input) {
    final mod = input.length % 4;
    if (mod == 0) return input;
    return input + '=' * (4 - mod);
  }

  bool _constEq(String a, String b) {
    if (a.length != b.length) return false;
    var result = 0;
    for (var i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }
}
