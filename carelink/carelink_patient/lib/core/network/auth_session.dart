import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract final class AuthSession {
  static const _storage = FlutterSecureStorage();
  static const _key = 'carelink.account.session.v1';
  static final changes = ValueNotifier<int>(0);
  static String? token, role, username;
  static Map<String, dynamic>? registration;
  static int generation = 0;
  static Future<void> _pending = Future.value();

  static Map<String, String> get headers => {
    if (token != null) 'Authorization': 'Bearer $token',
  };

  static Future<void> restore() async {
    try {
      final raw = await _storage.read(key: _key);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final expires = DateTime.tryParse(data['expires_at'].toString());
      if (expires == null ||
          !expires.isAfter(DateTime.now()) ||
          !['patient', 'admin'].contains(data['role'])) {
        await _storage.delete(key: _key);
        return;
      }
      token = data['token'] as String;
      role = data['role'] as String;
      username = data['username'] as String;
      generation++;
    } catch (_) {
      token = null;
      role = null;
      username = null;
    }
  }

  static Future<void> begin(
    Map<String, dynamic> data, {
    bool newAccount = false,
  }) async {
    await _pending.catchError((Object _) {});
    final value = data['token'] as String;
    final accountRole = data['role'] as String;
    if (!['patient', 'admin'].contains(accountRole)) {
      throw StateError('Unknown account role.');
    }
    // Store only the session, never a password, recovery code or medical profile.
    try {
      await _storage.write(
        key: _key,
        value: jsonEncode({
          'token': value,
          'role': accountRole,
          'username': data['username'],
          'expires_at': data['expires_at'],
        }),
      );
    } catch (_) {
      // Still allow the account to be used in memory if device secure storage is unavailable.
      // Registration must not lose the one-time recovery code after the server creates the account.
    }
    token = value;
    role = accountRole;
    username = data['username'] as String;
    registration = newAccount ? Map<String, dynamic>.from(data) : null;
    generation++;
    changes.value++;
  }

  static void completeRegistration() {
    registration = null;
    changes.value++;
  }

  static Future<void> clear() {
    token = null;
    role = null;
    username = null;
    registration = null;
    generation++;
    changes.value++;
    _pending = _pending.catchError((Object _) {}).then((_) async {
      await _storage.delete(key: _key);
    });
    return _pending;
  }

  static void check(int original) {
    if (generation != original) {
      throw StateError('The account session changed.');
    }
  }

  static void expired(int original) {
    if (generation == original && token != null) {
      unawaited(clear().catchError((Object _) {}));
    }
  }
}
