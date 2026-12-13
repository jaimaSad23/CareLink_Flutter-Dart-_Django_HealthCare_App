// ==================================================
// API CLIENT
// PURPOSE: The ONE place that sends HTTP requests to Django.
//          - uses shared ApiConfig; patient is identified by the authenticated account
//          - turns JSON responses into Dart maps
//          - turns every failure into an ApiException with a friendly message
// USED BY: medicine_api_service.dart, prescription_api_service.dart
// ==================================================

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'api_config.dart';
import 'session_http.dart';
import 'auth_session.dart';

/// An error the screens can show directly: `exception.message`.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  /// Field errors from Django, e.g. {"name": ["This field is required."]}
  final Map<String, dynamic> fieldErrors;

  ApiException(this.message, {this.statusCode, this.fieldErrors = const {}});

  @override
  String toString() => message;
}

class ApiClient {
  /// The HTTP client can be injected for custom networking.
  final http.Client _httpClient;

  ApiClient({http.Client? httpClient})
    : _httpClient = httpClient == null
          ? SessionHttp.shared
          : SessionHttp(httpClient);

  // SECTION 1: Request helpers (GET, POST, PATCH, DELETE, multipart upload)

  Future<dynamic> get(String path, {Map<String, String>? query}) {
    return _send(() => _httpClient.get(_url(path, query), headers: _headers()));
  }

  Future<dynamic> postJson(
    String path,
    Map<String, dynamic> body, {
    Duration? timeout,
  }) {
    return _send(
      () => _httpClient.post(
        _url(path),
        headers: _headers(json: true),
        body: jsonEncode(body),
      ),
      timeout: timeout,
    );
  }

  Future<dynamic> patchJson(String path, Map<String, dynamic> body) {
    return _send(
      () => _httpClient.patch(
        _url(path),
        headers: _headers(json: true),
        body: jsonEncode(body),
      ),
    );
  }

  Future<dynamic> delete(String path) {
    return _send(() => _httpClient.delete(_url(path), headers: _headers()));
  }

  /// Uploads one file as multipart/form-data (used for the prescription image).
  Future<dynamic> postFile(
    String path,
    String fieldName,
    File file, {
    Duration? timeout,
  }) {
    return _send(() async {
      final epoch = AuthSession.generation;
      final request = http.MultipartRequest('POST', _url(path))
        ..headers.addAll(_headers())
        ..files.add(await http.MultipartFile.fromPath(fieldName, file.path));
      AuthSession.check(epoch);
      return http.Response.fromStream(await _httpClient.send(request));
    }, timeout: timeout);
  }

  // SECTION 2: URL and headers

  Uri _url(String path, [Map<String, String>? query]) {
    return Uri.parse('${ApiConfig.baseUrl}$path')
        .replace(queryParameters: query);
  }

  Map<String, String> _headers({bool json = false}) {
    return {
      'Accept': 'application/json',
      if (json) 'Content-Type': 'application/json',
    };
  }

  // SECTION 3: Send + error handling
  // Every problem becomes an ApiException so screens only need one catch.

  Future<dynamic> _send(
    Future<http.Response> Function() request, {
    Duration? timeout,
  }) async {
    final http.Response response;
    try {
      response = await request().timeout(
        timeout ?? const Duration(seconds: 20),
      );
    } on SocketException {
      throw ApiException(_unreachable);
    } on http.ClientException {
      throw ApiException(_unreachable);
    } on TimeoutException {
      throw ApiException(
        'The server took too long to answer. Please try again.',
      );
    }

    if (response.statusCode == 204) return null; // e.g. successful DELETE

    final dynamic body = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (body == null) {
        throw ApiException('The server returned an invalid response.');
      }
      return body;
    }
    throw _errorFrom(response.statusCode, body);
  }

  // Most "login does not work" reports are a wrong server address, so show it.
  static const _unreachable =
      'CareLink could not connect. Check your internet connection and try again.';

  dynamic _decode(http.Response response) {
    if (response.body.isEmpty) return null;
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      return null; // e.g. an HTML error page
    }
  }

  ApiException _errorFrom(int statusCode, dynamic body) {
    // {"detail": "...", "code": "..."} → use the server's message
    if (body is Map<String, dynamic> && body['detail'] is String) {
      final message = body['detail'] as String;
      return ApiException(message, statusCode: statusCode);
    }
    // {"field": ["error"]} → show the first error, keep all for forms
    if (statusCode == 400 && body is Map<String, dynamic>) {
      return ApiException(
        _firstFieldError(body),
        statusCode: statusCode,
        fieldErrors: body,
      );
    }
    if (statusCode >= 300 && statusCode < 400) {
      return ApiException('Server redirected the request. Check the configured API address and HTTP/HTTPS.', statusCode: statusCode);
    }
    if (statusCode == 400) {
      return ApiException('Server rejected the request. Check the API address and Django allowed hosts.', statusCode: statusCode);
    }
    if (statusCode == 401) {
      return ApiException(
        'Invalid credentials or expired session.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 403) {
      return ApiException(
        'You do not have permission for this action.',
        statusCode: statusCode,
      );
    }
    if (statusCode >= 500) {
      return ApiException(
        'CareLink server is unavailable (HTTP $statusCode). Check the backend and database connection.',
        statusCode: statusCode,
      );
    }
    if (statusCode == 404) {
      return ApiException('This item was not found.', statusCode: statusCode);
    }
    if (statusCode == 429) {
      return ApiException(
        'Too many requests. Please try again later.',
        statusCode: statusCode,
      );
    }
    return ApiException(
      'Something went wrong. Please try again.',
      statusCode: statusCode,
    );
  }

  /// Finds the first readable message inside nested DRF errors.
  String _firstFieldError(dynamic errors) {
    if (errors is String) return errors;
    if (errors is List && errors.isNotEmpty) {
      return _firstFieldError(errors.first);
    }
    if (errors is Map && errors.isNotEmpty) {
      return _firstFieldError(errors.values.first);
    }
    return 'Please check the information and try again.';
  }
}
