import 'dart:async';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'auth_session.dart';

/// Adds the account token only to CareLink API requests. Discards responses
/// from an earlier login so static counts cannot leak between accounts.
///
/// Speed: successful GET responses are kept in memory for a short time and
/// identical GETs that are already in flight are shared, so opening a page
/// again or switching tabs shows data instantly. Any change (POST, PATCH,
/// DELETE) or a profile/account switch clears the cache.
class SessionHttp extends http.BaseClient {
  SessionHttp([http.Client? inner]) : _inner = inner ?? http.Client();
  final http.Client _inner;
  static final shared = SessionHttp();

  /// How long a GET response is reused without asking the server again.
  static const freshFor = Duration(seconds: 30);

  /// Data that must always be live (or must never be stored).
  static const _neverCache = [
    '/api/auth/',
    '/api/patient/notifications/',
    '/api/ai-chat',
    '/api/chat',
    '/slots/',
    '/report/',
    '/api/patient/profiles/',
    '/api/patient/emergency-contacts/',
    '/api/admin/',
  ];

  static final Map<String, _Cached> _cache = {};
  static final Map<String, Future<_Cached>> _inFlight = {};
  static int _cacheGeneration = -1;

  /// Forget every stored response (pull-to-refresh, logout, profile switch).
  static void invalidate() {
    _cache.clear();
    _inFlight.clear();
  }

  static bool _cacheable(http.BaseRequest request) =>
      request.method == 'GET' &&
      !_neverCache.any(request.url.path.contains);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final epoch = AuthSession.generation;
    final base = Uri.parse(ApiConfig.baseUrl);
    if (request.url.origin != base.origin ||
        !request.url.path.startsWith('/api/')) {
      throw StateError('Invalid CareLink API destination.');
    }
    if (_cacheGeneration != epoch) {
      invalidate();
      _cacheGeneration = epoch;
    }
    request.headers.addAll(AuthSession.headers);
    request.followRedirects = false;

    if (!_cacheable(request)) {
      final result = await _fetch(request, epoch);
      // A change on the server makes every stored list potentially stale.
      if (request.method != 'GET' && result.status < 400) invalidate();
      return result.toStreamed(request);
    }

    final key = request.url.toString();
    final hit = _cache[key];
    if (hit != null && DateTime.now().difference(hit.at) < freshFor) {
      return hit.toStreamed(request);
    }
    final shared = _inFlight[key] ??= _fetch(request, epoch).whenComplete(
      () => _inFlight.remove(key),
    );
    final result = await shared;
    AuthSession.check(epoch);
    if (result.status == 200 && epoch == AuthSession.generation) {
      _cache[key] = result;
    }
    return result.toStreamed(request);
  }

  Future<_Cached> _fetch(http.BaseRequest request, int epoch) async {
    final streamed = await _inner.send(request);
    final response = await http.Response.fromStream(streamed);
    AuthSession.check(epoch);
    if (response.statusCode == 401) AuthSession.expired(epoch);
    return _Cached(
      status: response.statusCode,
      body: response.bodyBytes,
      headers: response.headers,
      reason: response.reasonPhrase,
      at: DateTime.now(),
    );
  }

  @override
  void close() => _inner.close();
}

class _Cached {
  const _Cached({
    required this.status,
    required this.body,
    required this.headers,
    required this.reason,
    required this.at,
  });

  final int status;
  final List<int> body;
  final Map<String, String> headers;
  final String? reason;
  final DateTime at;

  http.StreamedResponse toStreamed(http.BaseRequest request) =>
      http.StreamedResponse(
        Stream.value(body),
        status,
        contentLength: body.length,
        headers: headers,
        request: request,
        reasonPhrase: reason,
      );
}
