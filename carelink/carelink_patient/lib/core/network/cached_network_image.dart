import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Disk cache for product photos served by the backend.
///
/// The first view downloads the photo once; every later view (also after an
/// app restart) is read from the phone's cache folder, so lists show photos
/// instantly. Uses only dart:io, so no extra package is needed.
class DiskImageCache {
  DiskImageCache._();

  static Directory? _dir;
  static final Map<String, Future<Uint8List?>> _inFlight = {};
  static final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..maxConnectionsPerHost = 3;

  static Future<Directory> _folder() async {
    final existing = _dir;
    if (existing != null) return existing;
    // On Android/iOS systemTemp is the app's private cache directory.
    final dir = Directory('${Directory.systemTemp.path}/carelink_images');
    if (!await dir.exists()) await dir.create(recursive: true);
    return _dir = dir;
  }

  /// FNV-1a 64-bit: a stable file name for a URL.
  static String _name(String url) {
    var hash = 0xcbf29ce484222325;
    for (final unit in url.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x100000001b3) & 0xFFFFFFFFFFFFFFFF;
    }
    return hash.toUnsigned(64).toRadixString(16);
  }

  static Future<Uint8List?> bytes(String url) {
    return _inFlight.putIfAbsent(url, () async {
      try {
        final file = File('${(await _folder()).path}/${_name(url)}');
        if (await file.exists()) {
          if (DateTime.now().difference(await file.lastModified()) < const Duration(days: 7)) {
            final cached = await file.readAsBytes();
            if (cached.isNotEmpty) return cached;
          }
          await file.delete();
        }
        HttpClientRequest? request;
        var timedOut = false;
        final data = await (() async {
          request = await _client.getUrl(Uri.parse(url));
          if (timedOut) { request!.abort(); return null; }
          final response = await request!.close();
          if (response.statusCode != HttpStatus.ok ||
              response.headers.contentType?.primaryType != 'image') {
            request!.abort();
            return null;
          }
          return consolidateHttpClientResponseBytes(response);
        })().timeout(const Duration(seconds: 25), onTimeout: () {
          timedOut = true;
          request?.abort();
          return null;
        });
        if (data == null || data.isEmpty) return null;
        final tmp = File('${file.path}.part');
        await tmp.writeAsBytes(data, flush: true);
        await tmp.rename(file.path);
        return data;
      } catch (_) {
        return null;
      } finally {
        // Keep the map small; the file (or memory cache) serves repeats.
        unawaited(Future<void>.delayed(Duration.zero, () => _inFlight.remove(url)));
      }
    });
  }

  static Future<void> evict(String url) async {
    try {
      final file = File('${(await _folder()).path}/${_name(url)}');
      if (await file.exists()) await file.delete();
    } catch (_) { /* Cache eviction is best effort. */ }
  }

  /// Downloads photos in the background so they are ready before the
  /// patient opens the medicine tab.
  static void warm(Iterable<String> urls) {
    for (final url in urls) {
      if (url.isNotEmpty) unawaited(bytes(url));
    }
  }
}

/// An [ImageProvider] backed by [DiskImageCache].
@immutable
class CachedNetworkImage extends ImageProvider<CachedNetworkImage> {
  const CachedNetworkImage(this.url);

  final String url;

  @override
  Future<CachedNetworkImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<CachedNetworkImage>(this);

  @override
  ImageStreamCompleter loadImage(
    CachedNetworkImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(
    codec: _load(decode),
    scale: 1,
    debugLabel: url,
  );

  Future<ui.Codec> _load(ImageDecoderCallback decode) async {
    final data = await DiskImageCache.bytes(url);
    if (data == null || data.isEmpty) {
      PaintingBinding.instance.imageCache.evict(this);
      throw StateError('Image unavailable: $url');
    }
    try {
      return await decode(await ui.ImmutableBuffer.fromUint8List(data));
    } catch (_) {
      await DiskImageCache.evict(url);
      PaintingBinding.instance.imageCache.evict(this);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is CachedNetworkImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
