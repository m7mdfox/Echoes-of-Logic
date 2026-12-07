import 'package:shelf/shelf.dart';

import '../storage/backend_stores.dart';
import 'jwt_service.dart';

/// Extracts the authenticated user id from a Bearer JWT, or null.
String? authenticatedUserId(Request request, JwtService jwt) {
  final auth = request.headers['authorization'];
  if (auth == null || !auth.toLowerCase().startsWith('bearer ')) return null;
  final token = auth.substring(7).trim();
  final payload = jwt.verify(token);
  if (payload == null) return null;
  return payload['sub']?.toString();
}

/// Enforces PEGI-7 parental consent for child accounts.
/// Returns null on success, or a shelf Response (403) on failure.
Future<Response?> parentalConsentGate(
  Request request,
  JwtService jwt,
  AuthStore store,
) async {
  final userId = authenticatedUserId(request, jwt);
  if (userId == null) {
    return Response(
      401,
      body: '{"error":"unauthorized"}',
      headers: {'content-type': 'application/json'},
    );
  }
  final user = await store.findById(userId);
  if (user == null) {
    return Response(
      401,
      body: '{"error":"unauthorized"}',
      headers: {'content-type': 'application/json'},
    );
  }
  if (user.isChildAccount && !user.parentalConsentGranted) {
    return Response(
      403,
      body: '{"error":"parental_consent_required"}',
      headers: {'content-type': 'application/json'},
    );
  }
  return null;
}
