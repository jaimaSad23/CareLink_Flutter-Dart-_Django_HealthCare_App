import 'package:flutter/foundation.dart';

import '../network/medication_api_client.dart';

/// A family member's phone number from the Family Care Hub.
@immutable
class EmergencyContact {
  const EmergencyContact({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phone,
  });

  final String id;
  final String name;
  final String relationship;
  final String phone;

  factory EmergencyContact.fromJson(Map<String, dynamic> json) =>
      EmergencyContact(
        id: '${json['id']}',
        name: '${json['name'] ?? ''}',
        relationship: '${json['relationship'] ?? ''}',
        phone: '${json['phone'] ?? ''}',
      );
}

/// Loads emergency contacts and understands "call my mother" style commands.
abstract final class EmergencyContacts {
  static List<EmergencyContact>? _cache;
  static DateTime? _loadedAt;

  static Future<List<EmergencyContact>> load({bool refresh = false}) async {
    final fresh =
        _loadedAt != null &&
        DateTime.now().difference(_loadedAt!) < const Duration(minutes: 5);
    if (!refresh && fresh && _cache != null) return _cache!;
    try {
      final data =
          await ApiClient().get('/api/patient/emergency-contacts/')
              as Map<String, dynamic>;
      _cache = (data['contacts'] as List? ?? const [])
          .whereType<Map>()
          .map((e) => EmergencyContact.fromJson(Map<String, dynamic>.from(e)))
          .where((c) => c.phone.isNotEmpty)
          .toList();
      _loadedAt = DateTime.now();
    } catch (_) {
      _cache ??= const [];
    }
    return _cache!;
  }

  /// Clears the cache after family numbers are edited.
  static void invalidate() {
    _cache = null;
    _loadedAt = null;
  }

  // Ways people name their relatives (English, Banglish and Bangla).
  static const Map<String, List<String>> _relations = {
    'mother': ['mother', 'mom', 'mum', 'mommy', 'mummy', 'ammu', 'amma', 'ammi', 'ma', 'maa', 'আম্মু', 'আম্মা', 'মা'],
    'father': ['father', 'dad', 'daddy', 'abbu', 'abba', 'baba', 'papa', 'আব্বু', 'আব্বা', 'বাবা'],
    'wife': ['wife', 'bou', 'bow', 'বউ', 'স্ত্রী'],
    'husband': ['husband', 'shami', 'স্বামী'],
    'brother': ['brother', 'bhai', 'bhaiya', 'vai', 'ভাই', 'ভাইয়া'],
    'sister': ['sister', 'apu', 'apa', 'bon', 'আপু', 'আপা', 'বোন'],
    'son': ['son', 'chele', 'ছেলে'],
    'daughter': ['daughter', 'meye', 'মেয়ে'],
    'grand': ['grandmother', 'grandfather', 'grandma', 'grandpa', 'nani', 'nana', 'dadi', 'dada', 'নানু', 'নানা', 'দাদু', 'দাদা'],
    'uncle': ['uncle', 'chacha', 'mama', 'khalu', 'চাচা', 'মামা'],
    'aunt': ['aunt', 'auntie', 'khala', 'fupi', 'chachi', 'mami', 'খালা', 'ফুপু', 'চাচি', 'মামি'],
    'friend': ['friend', 'bondhu', 'বন্ধু'],
  };

  static String _norm(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// "call my mother", "ring abbu now", "আম্মুকে কল করো" -> "mother" / "abbu".
  /// Returns null for anything else (including "call 999" and "call a doctor").
  static String? callTarget(String text) {
    final s = _norm(text);
    final english = RegExp(
      r'^(?:please |hey |ok |okay )?(?:can you |could you )?(?:call|ring|phone|dial)(?: to)? (?:my |our )?(.+?)(?: (?:now|please|immediately|right now|for me|quickly))*$',
    ).firstMatch(s);
    final bangla = RegExp(
      r'^(?:আমার )?(.+?)(?:কে|কেও)? (?:কল|ফোন) (?:করো|করুন|দাও|দিন|কর)$',
    ).firstMatch(s);
    final target = (english ?? bangla)?.group(1)?.trim();
    if (target == null || target.isEmpty) return null;
    if (RegExp(
      r'\b(?:999|9 9 9|ambulance|emergency|police|doctor|dr|hospital|clinic)\b',
    ).hasMatch(target)) {
      return null;
    }
    return target;
  }

  /// Finds the contact a spoken target refers to (relationship or name).
  static EmergencyContact? match(String target, List<EmergencyContact> contacts) {
    final t = _norm(target).replaceAll(RegExp(r'(কে|কেও)$'), '');
    if (t.isEmpty) return null;
    String? group;
    for (final entry in _relations.entries) {
      if (entry.value.any((w) => t == w || t.split(' ').contains(w))) {
        group = entry.key;
        break;
      }
    }
    if (group != null) {
      final words = _relations[group]!;
      for (final c in contacts) {
        final rel = _norm(c.relationship).split(' ');
        if (rel.contains(group) || words.any(rel.contains)) return c;
      }
    }
    for (final c in contacts) {
      final name = _norm(c.name);
      if (name == t || name.split(' ').contains(t) || (t.length >= 3 && name.contains(t))) {
        return c;
      }
    }
    return null;
  }
}
