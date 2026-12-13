import 'dart:async';
import 'dart:io';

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
    '/api/patient/profile/documents/',
    '/api/patient/profile/prescriptions/',
    '/api/patient/emergency-contacts/',
    '/api/admin/',
  ];

  /// Public catalogues saved on the phone. On a cold start the saved copy is
  /// shown at once (one time per app run) while the server is asked for the
  /// latest version in the background. Never user-specific data.
  static const _persistPaths = {
    '/api/doctors/',
    '/api/categories/',
    '/api/medicines/',
    '/api/labs/catalogue/',
  };
  static final Set<String> _diskServed = {};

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
    final persist = _persistable(request.url);
    if (persist && hit == null && _diskServed.add(key)) {
      final saved = await _CatalogueDisk.read(key);
      if (saved != null) {
        // Show the saved copy now; refresh memory and disk in the background.
        unawaited(_refreshInBackground(request, key, epoch));
        return saved.toStreamed(request);
      }
    }
    final shared = _inFlight[key] ??= _fetch(request, epoch).whenComplete(
      () => _inFlight.remove(key),
    );
    final result = await shared;
    AuthSession.check(epoch);
    if (result.status == 200 && epoch == AuthSession.generation) {
      _cache[key] = result;
      if (persist) unawaited(_CatalogueDisk.write(key, result.body));
    }
    return result.toStreamed(request);
  }

  static bool _persistable(Uri url) =>
      url.query.isEmpty && _persistPaths.contains(url.path);

  Future<void> _refreshInBackground(
    http.BaseRequest original,
    String key,
    int epoch,
  ) async {
    try {
      final copy = http.Request('GET', original.url)
        ..headers.addAll(original.headers)
        ..followRedirects = false;
      final result = await (_inFlight[key] ??= _fetch(copy, epoch)
          .whenComplete(() => _inFlight.remove(key)));
      if (result.status == 200 && epoch == AuthSession.generation) {
        _cache[key] = result;
        await _CatalogueDisk.write(key, result.body);
      }
    } catch (_) {
      // Offline: the saved copy stays in use.
    }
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

/// Files for [SessionHttp]'s saved catalogues (app cache folder).
abstract final class _CatalogueDisk {
  static Directory? _dir;

  static Future<File> _file(String key) async {
    final dir = _dir ??= Directory('${Directory.systemTemp.path}/carelink_api');
    if (!await dir.exists()) await dir.create(recursive: true);
    var hash = 0xcbf29ce484222325;
    for (final unit in key.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return File('${dir.path}/${hash.toUnsigned(64).toRadixString(16)}.json');
  }

  static Future<_Cached?> read(String key) async {
    try {
      final file = await _file(key);
      if (!await file.exists()) return null;
      final body = await file.readAsBytes();
      if (body.isEmpty) return null;
      return _Cached(
        status: 200,
        body: body,
        headers: const {'content-type': 'application/json'},
        reason: 'OK',
        // Old on purpose: the next request asks the server again.
        at: DateTime.fromMillisecondsSinceEpoch(0),
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> write(String key, List<int> body) async {
    try {
      final file = await _file(key);
      final tmp = File('${file.path}.part');
      await tmp.writeAsBytes(body, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // Saving is best effort.
    }
  }
}
