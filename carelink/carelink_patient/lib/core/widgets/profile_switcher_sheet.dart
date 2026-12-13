import 'package:flutter/material.dart';

import '../../features/home/presentation/pages/patient_profile_hub.dart';
import '../../features/home/presentation/pages/profile_support_pages.dart';
import '../network/auth_session.dart';
import '../network/profile_mode.dart';
import '../theme/carelink_colors.dart';

/// Opens the profile switcher (Facebook-style "switch profile").
///
/// [showProfileLink] adds an "Open profile" row for the avatar menu.
Future<void> showProfileSwitcher(
  BuildContext context, {
  bool showProfileLink = true,
  VoidCallback? onProfileClosed,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: const Color(0xFFF4FBF8),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (sheetContext) => ProfileSwitcherPanel(
    onOpenProfile: showProfileLink
        ? () async {
            Navigator.of(sheetContext).pop();
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const PatientProfileHub()),
            );
            onProfileClosed?.call();
          }
        : null,
    onManageFamily: () {
      Navigator.of(sheetContext).pop();
      Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => const FamilyCarePage()),
      );
    },
    onSwitched: () {
      if (Navigator.of(sheetContext).canPop()) Navigator.of(sheetContext).pop();
    },
  ),
);

/// List of the main profile and every family profile; tap one to act as them.
class ProfileSwitcherPanel extends StatefulWidget {
  const ProfileSwitcherPanel({
    super.key,
    this.onOpenProfile,
    this.onManageFamily,
    this.onSwitched,
    this.embedded = false,
  });

  final VoidCallback? onOpenProfile;
  final VoidCallback? onManageFamily;
  final VoidCallback? onSwitched;

  /// Drawn inside a page (Family Care Hub) instead of a bottom sheet.
  final bool embedded;

  @override
  State<ProfileSwitcherPanel> createState() => _ProfileSwitcherPanelState();
}

class _ProfileSwitcherPanelState extends State<ProfileSwitcherPanel> {
  late Future<List<CareProfile>> _profiles = ProfileMode.load();
  int? _switchingTo; // -1 = main profile
  String? _error;

  Future<void> _switch(CareProfile profile) async {
    if (profile.active || _switchingTo != null) return;
    setState(() {
      _switchingTo = profile.memberId ?? -1;
      _error = null;
    });
    try {
      await ProfileMode.switchTo(profile);
      // The app reopens on Home for the new profile; close the sheet if it is still shown.
      if (mounted) widget.onSwitched?.call();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Could not switch profile. ${e.toString().replaceFirst('Exception: ', '')}';
          _profiles = ProfileMode.load();
        });
      }
    } finally {
      if (mounted) setState(() => _switchingTo = null);
    }
  }

  Widget _avatar(CareProfile p) => CircleAvatar(
    radius: 22,
    backgroundColor: p.isMain ? green : mint,
    child: Text(
      p.name.trim().isEmpty ? '?' : p.name.trim()[0].toUpperCase(),
      style: TextStyle(
        color: p.isMain ? Colors.white : green,
        fontWeight: FontWeight.w800,
        fontSize: 18,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = FutureBuilder<List<CareProfile>>(
      future: _profiles,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                const Text('Could not load your profiles.'),
                TextButton(
                  onPressed: () => setState(() => _profiles = ProfileMode.load()),
                  child: const Text('Try again'),
                ),
              ],
            ),
          );
        }
        final profiles = snapshot.data ?? const <CareProfile>[];
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in profiles)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: p.active ? const Color(0xFFE2F6EE) : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(color: p.active ? green : cardBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 4,
                    ),
                    leading: _avatar(p),
                    title: Text(
                      p.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(p.subtitle),
                    trailing: _switchingTo == (p.memberId ?? -1)
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : p.active
                        ? const Icon(Icons.check_circle_rounded, color: green)
                        : const Text(
                            'Switch',
                            style: TextStyle(
                              color: green,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                    onTap: () => _switch(p),
                  ),
                ),
              ),
            if (profiles.length == 1)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  'Add family members to book doctors, lab tests and medicines from their own profile.',
                  style: TextStyle(color: muted),
                ),
              ),
          ],
        );
      },
    );

    final body = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(Icons.switch_account_rounded, color: green),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Profile mode',
                style: TextStyle(
                  color: navy,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (AuthSession.familyMode)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Acting as ${AuthSession.familyName ?? 'family'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        const Text(
          'Choose whose profile to use. Appointments, lab tests, medicine orders, prescriptions and reminders are saved to the active profile.',
          style: TextStyle(color: muted, fontSize: 12.5, height: 1.35),
        ),
        const SizedBox(height: 14),
        list,
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(_error!, style: const TextStyle(color: Colors.red)),
          ),
        if (!widget.embedded) ...[
          const Divider(height: 22),
          if (widget.onOpenProfile != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_outline_rounded, color: navy),
              title: const Text('Open profile & settings'),
              onTap: widget.onOpenProfile,
            ),
          if (!AuthSession.familyMode && widget.onManageFamily != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.group_add_outlined, color: navy),
              title: const Text('Add or edit family members'),
              onTap: widget.onManageFamily,
            ),
        ],
      ],
    );

    if (widget.embedded) return body;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        18,
        10,
        18,
        18 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: cardBorder,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          body,
        ],
      ),
    );
  }
}
