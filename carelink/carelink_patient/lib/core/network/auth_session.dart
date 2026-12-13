import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

abstract final class AuthSession {
  static const _storage = FlutterSecureStorage();
  static const _key = 'carelink.account.session.v1';
  static const _familyMarker = 'carelink.family.reminder-refresh';
  static bool refreshRemindersOnRestore = false;

  static Future<void> markFamilySwitch() => _storage.write(key: _familyMarker, value: '1');
  static Future<void> clearFamilyMarker() async {
    try { await _storage.delete(key: _familyMarker); } catch (_) {}
  }
  static final changes = ValueNotifier<int>(0);
  static String? token, role, username;
  static Map<String, dynamic>? registration;
  static int generation = 0;
  static String? _ownerToken, _ownerUsername, familyName;
  static bool get familyMode => _ownerToken != null;

  /// ID of the family member whose profile is active (null on the main profile).
  static int? familyMemberId;

  /// Switches to a family profile. Works from the main profile and directly
  /// from another family profile (the account holder's session is kept).
  static void useFamily(Map<String, dynamic> data) {
    final value = data['token'];
    if (token == null || role != 'patient' || value is! String || value.isEmpty || data['role'] != 'patient') {
      throw StateError('Could not switch family profile.');
    }
    if (!familyMode) {
      _ownerToken = token;
      _ownerUsername = username;
    }
    final id = data['member_id'];
    familyMemberId = id is int ? id : int.tryParse('$id');
    token = value;
    username = data['username']?.toString();
    familyName = data['display_name']?.toString() ?? 'Family profile';
    generation++;
    changes.value++;
  }

  static void returnToOwner() {
    if (!familyMode) return;
    token = _ownerToken;
    username = _ownerUsername;
    _ownerToken = null;
    _ownerUsername = null;
    familyName = null;
    familyMemberId = null;
    generation++;
    changes.value++;
  }

  static Future<void> _pending = Future.value();

  static Map<String, String> get headers => {
    if (token != null) 'Authorization': 'Bearer $token',
  };

  static Future<void> restore() async {
    try {
      refreshRemindersOnRestore = await _storage.read(key: _familyMarker) == '1';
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
      final storedToken = data['token'];
      if (storedToken is! String || storedToken.isEmpty) {
        await _storage.delete(key: _key);
        return;
      }
      token = storedToken;
      role = data['role'] as String;
      username = data['username']?.toString() ?? '';
      generation++;
    } catch (_) {
      // Corrupted or unreadable secure storage (e.g. after reinstalling the app on
      // Android) must not trap the user: forget it so a fresh login can be saved.
      token = null;
      role = null;
      username = null;
      try {
        await _storage.delete(key: _key);
      } catch (_) {}
    }
  }

  static Future<void> begin(
    Map<String, dynamic> data, {
    bool newAccount = false,
  }) async {
    await _pending.catchError((Object _) {});
    final value = data['token'];
    final accountRole = data['role'];
    if (value is! String || value.isEmpty || accountRole is! String) {
      throw StateError('The server returned an incomplete login response.');
    }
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
    _ownerToken = null;
    _ownerUsername = null;
    familyName = null;
    familyMemberId = null;
    token = value;
    role = accountRole;
    username = data['username']?.toString() ?? '';
    registration = newAccount ? Map<String, dynamic>.from(data) : null;
    generation++;
    changes.value++;
  }

  static void completeRegistration() {
    registration = null;
    changes.value++;
  }

  static Future<void> clear() {
    _ownerToken = null;
    _ownerUsername = null;
    familyName = null;
    familyMemberId = null;
    token = null;
    role = null;
    username = null;
    registration = null;
    generation++;
    changes.value++;
    _pending = _pending.catchError((Object _) {}).then((_) async {
      await _storage.delete(key: _key);
      await clearFamilyMarker();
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
