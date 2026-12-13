import '../../features/my_medication/data/reminder_service.dart';
import 'auth_session.dart';
import 'medication_api_client.dart';

/// One profile the account holder can act as: themself or a family member.
class CareProfile {
  const CareProfile({
    required this.memberId,
    required this.name,
    required this.subtitle,
    required this.active,
  });

  /// Null for the account holder's own (main) profile.
  final int? memberId;
  final String name;
  final String subtitle;
  final bool active;

  bool get isMain => memberId == null;
}

/// Profile mode: like switching between your own account and the pages you
/// manage. Everything booked, ordered or uploaded while a family profile is
/// active is saved to that person's records.
abstract final class ProfileMode {
  static final _api = ApiClient();

  static Future<List<CareProfile>> load() async {
    final data = await _api.get('/api/patient/profiles/') as Map<String, dynamic>;
    final active = data['active'];
    final main = Map<String, dynamic>.from(data['main'] as Map? ?? const {});
    final profiles = <CareProfile>[
      CareProfile(
        memberId: null,
        name: '${main['name'] ?? 'Me'}',
        subtitle: 'Main profile · @${main['username'] ?? ''}',
        active: active == 'main',
      ),
    ];
    for (final raw in (data['members'] as List? ?? const []).whereType<Map>()) {
      final m = Map<String, dynamic>.from(raw);
      final id = m['id'] is int ? m['id'] as int : int.tryParse('${m['id']}');
      if (id == null) continue;
      final age = m['age'] == null ? '' : ' · ${m['age']} yrs';
      profiles.add(
        CareProfile(
          memberId: id,
          name: '${m['full_name'] ?? 'Family member'}',
          subtitle: '${m['relationship'] ?? 'Family'}$age',
          active: active == id,
        ),
      );
    }
    return profiles;
  }

  /// Makes [profile] the active profile for the whole app.
  static Future<void> switchTo(CareProfile profile) async {
    final generation = AuthSession.generation;
    if (profile.isMain) {
      if (!AuthSession.familyMode) return;
      await _api.postJson('/api/patient/profile/family/return/', {});
      await ReminderService.clearAccountReminders();
      if (generation == AuthSession.generation) AuthSession.returnToOwner();
      return;
    }
    final data =
        await _api.postJson(
              '/api/patient/profile/family/${profile.memberId}/switch/',
              {},
            )
            as Map<String, dynamic>;
    if (generation != AuthSession.generation) return;
    await AuthSession.markFamilySwitch();
    await ReminderService.clearAccountReminders();
    if (generation != AuthSession.generation) return;
    AuthSession.useFamily({...data, 'member_id': data['member_id'] ?? profile.memberId});
  }
}
