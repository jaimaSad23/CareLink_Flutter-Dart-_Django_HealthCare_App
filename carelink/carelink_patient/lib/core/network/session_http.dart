import 'dart:async';
import 'dart:io';
import 'dart:convert';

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
  // Render may need roughly one minute to wake up. Reads are safe to retry;
  // mutations are never replayed automatically.
  static const readTimeout = Duration(seconds: 85);
  static const _attemptTimeout = Duration(seconds: 24);
  static const _maxDiskAge = Duration(hours: 24);
  static int _revision = 0;

  /// Data that must always be live (or must never be stored).
  static const _neverCache = [
    '/api/auth/',
    '/api/health/',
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
    _revision++;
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
    AuthSession.check(epoch);
    final revision = _revision;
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
    final persist = _persistable(request.url) &&
        (request.url.path != '/api/labs/catalogue/' || AuthSession.token != null);
    if (persist && hit == null && _diskServed.add(key)) {
      final saved = await _CatalogueDisk.read(key);
      AuthSession.check(epoch);
      if (saved != null && revision == _revision) {
        // Show the saved copy now; refresh memory and disk in the background.
        unawaited(_refreshInBackground(request, key, epoch, revision));
        return saved.toStreamed(request);
      }
    }
    try {
      final result = await _sharedFetch(request, key, epoch);
      AuthSession.check(epoch);
      if (result.status == 200 && revision == _revision) {
        _cache[key] = result;
        if (persist && _isJson(result)) {
          unawaited(_CatalogueDisk.write(key, result.body));
        }
      }
      return result.toStreamed(request);
    } catch (_) {
      AuthSession.check(epoch);
      // No stale private records or schedules. Public catalogues can still be
      // browsed offline; checkout always checks the live server.
      if (persist && revision == _revision) {
        final saved = await _CatalogueDisk.read(key);
        AuthSession.check(epoch);
        if (saved != null && revision == _revision) return saved.toStreamed(request);
      }
      rethrow;
    }
  }

  static bool _persistable(Uri url) =>
      url.query.isEmpty && _persistPaths.contains(url.path);

  Future<void> _refreshInBackground(
    http.BaseRequest original,
    String key,
    int epoch,
    int revision,
  ) async {
    try {
      final copy = http.Request('GET', original.url)
        ..headers.addAll(original.headers)
        ..followRedirects = false;
      final result = await _sharedFetch(copy, key, epoch);
      if (result.status == 200 && _isJson(result) &&
          epoch == AuthSession.generation && revision == _revision) {
        _cache[key] = result;
        await _CatalogueDisk.write(key, result.body);
      }
    } catch (_) {
      // Offline: the saved copy stays in use.
    }
  }

  Future<_Cached> _sharedFetch(http.BaseRequest request, String key, int epoch) {
    final existing = _inFlight[key];
    if (existing != null) return existing;
    late final Future<_Cached> pending;
    pending = _fetch(request, epoch).whenComplete(() {
      if (identical(_inFlight[key], pending)) _inFlight.remove(key);
    });
    _inFlight[key] = pending;
    return pending;
  }

  static bool _isJson(_Cached response) {
    try {
      final value = jsonDecode(utf8.decode(response.body));
      return value is Map || value is List;
    } catch (_) {
      return false;
    }
  }

  Future<_Cached> _once(http.BaseRequest request, int epoch) async {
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

  Future<_Cached> _fetch(http.BaseRequest request, int epoch) async {
    if (request.method != 'GET') {
      // Do not automatically replay a booking, upload or payment.
      return _once(request, epoch).timeout(const Duration(seconds: 125));
    }
    final elapsed = Stopwatch()..start();
    const budget = Duration(seconds: 80);
    var pause = 2;
    Object? lastError;
    while (elapsed.elapsed < budget) {
      AuthSession.check(epoch);
      final remaining = budget - elapsed.elapsed;
      final limit = remaining < _attemptTimeout ? remaining : _attemptTimeout;
      final abort = Completer<void>();
      final copy = http.AbortableRequest('GET', request.url, abortTrigger: abort.future)
        ..headers.addAll(request.headers)
        ..followRedirects = false;
      try {
        final result = await _once(copy, epoch).timeout(limit);
        AuthSession.check(epoch);
        final retryable = const {408, 429, 500, 502, 503, 504}.contains(result.status) ||
            (result.status == 200 &&
             (result.headers['content-type'] ?? '').contains('text/html'));
        if (!retryable) return result;
        lastError = SocketException('CareLink server is temporarily unavailable (HTTP ${result.status}).');
      } on TimeoutException catch (error) {
        lastError = error;
      } on SocketException catch (error) {
        lastError = error;
      } on http.ClientException catch (error) {
        lastError = error;
      } finally {
        if (!abort.isCompleted) abort.complete();
      }
      final left = budget - elapsed.elapsed;
      if (left <= Duration.zero) break;
      final delay = Duration(seconds: pause);
      await Future<void>.delayed(left < delay ? left : delay);
      pause = pause < 8 ? pause * 2 : 12;
    }
    AuthSession.check(epoch);
    throw lastError ?? TimeoutException('CareLink server did not respond.');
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
      final modified = await file.lastModified();
      if (DateTime.now().difference(modified) > SessionHttp._maxDiskAge) return null;
      final body = await file.readAsBytes();
      if (body.isEmpty) return null;
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is! Map && decoded is! List) return null;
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
      final tmp = File('${file.path}.${DateTime.now().microsecondsSinceEpoch}.part');
      await tmp.writeAsBytes(body, flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // Saving is best effort.
    }
  }
}
