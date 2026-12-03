import 'dart:async';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_session.dart';

/// Adds the account token only to CareLink API requests. Discards responses
/// from an earlier login so static counts cannot leak between accounts.
class SessionHttp extends http.BaseClient {
  SessionHttp([http.Client? inner]) : _inner = inner ?? http.Client();
  final http.Client _inner;
  static final shared = SessionHttp();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final epoch = AuthSession.generation;
    final base = Uri.parse(ApiConfig.baseUrl);
    if (request.url.origin != base.origin ||
        !request.url.path.startsWith('/api/')) {
      throw StateError('Invalid CareLink API destination.');
    }
    request.headers.addAll(AuthSession.headers);
    request.followRedirects = false;
    final streamed = await _inner.send(request);
    final response = await http.Response.fromStream(streamed);
    AuthSession.check(epoch);
    if (response.statusCode == 401) AuthSession.expired(epoch);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
      request: request,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
