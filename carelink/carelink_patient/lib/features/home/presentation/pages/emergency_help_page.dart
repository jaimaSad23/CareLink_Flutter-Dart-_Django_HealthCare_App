import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/emergency_contacts.dart';
import '../../../../core/voice/emergency_support.dart';
import '../../../../core/voice/phone_caller.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';
import '../../../../core/widgets/carelink_ui.dart';
import 'profile_support_pages.dart';

/// Emergency Help: 999 plus every family number marked as an emergency
/// contact in the Family Care Hub. Tapping any entry calls it straight away.
class EmergencyHelpPage extends StatefulWidget {
  const EmergencyHelpPage({super.key});

  @override
  State<EmergencyHelpPage> createState() => _EmergencyHelpPageState();
}

class _EmergencyHelpPageState extends State<EmergencyHelpPage> {
  late Future<List<EmergencyContact>> _future;

  @override
  void initState() {
    super.initState();
    _future = EmergencyContacts.load(refresh: true);
  }

  void _reload() =>
      setState(() => _future = EmergencyContacts.load(refresh: true));

  void _notStarted(String number) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not start the call to $number.')),
    );
  }

  Future<void> _call999() async {
    if (!await EmergencySupport.callNow()) {
      _notStarted(EmergencySupport.emergencyNumber);
    }
  }

  Future<void> _callContact(EmergencyContact contact) async {
    if (!await PhoneCaller.call(contact.phone)) _notStarted(contact.phone);
  }

  Future<void> _openFamilyHub() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const FamilyCarePage()),
    );
    EmergencyContacts.invalidate();
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: const Text('Emergency Help'),
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
    ),
    body: SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          _reload();
          await _future;
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _EmergencyNumberCard(onCall: _call999),
            const SizedBox(height: 18),
            const SectionTitle(
              title: 'Family emergency contacts',
              icon: Icons.family_restroom_rounded,
            ),
            const SizedBox(height: 10),
            FutureBuilder<List<EmergencyContact>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const SizedBox(height: 220, child: CareLinkSkeleton(cards: 2));
                }
                final contacts = snapshot.data ?? const <EmergencyContact>[];
                if (contacts.isEmpty) {
                  return GlassCard(
                    child: EmptyState(
                      icon: Icons.contact_phone_outlined,
                      title: 'No emergency contacts yet',
                      message:
                          'In the Family Care Hub, add a phone number to a family member and turn on "Emergency contact".',
                      actionLabel: 'Open Family Care Hub',
                      onAction: _openFamilyHub,
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final contact in contacts)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ContactTile(
                          contact: contact,
                          onCall: () => _callContact(contact),
                        ),
                      ),
                    TextButton.icon(
                      onPressed: _openFamilyHub,
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Manage contacts in Family Care Hub'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}

class _EmergencyNumberCard extends StatelessWidget {
  const _EmergencyNumberCard({required this.onCall});

  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Material(
    color: danger,
    borderRadius: BorderRadius.circular(22),
    elevation: 3,
    shadowColor: danger.withValues(alpha: .4),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onCall,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .2),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.call_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
            const SizedBox(width: 14),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '999',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.5,
                    ),
                  ),
                  Text(
                    'National emergency service · Ambulance, police, fire',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.white),
          ],
        ),
      ),
    ),
  );
}

class _ContactTile extends StatelessWidget {
  const _ContactTile({required this.contact, required this.onCall});

  final EmergencyContact contact;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => GlassCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: onCall,
    child: Row(
      children: [
        const IconBadge(icon: Icons.person_outline_rounded, size: 44),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                contact.name,
                style: const TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
              Text(
                [
                  if (contact.relationship.isNotEmpty) contact.relationship,
                  contact.phone,
                ].join(' · '),
                style: const TextStyle(color: muted, fontSize: 12.5),
              ),
            ],
          ),
        ),
        Container(
          width: 42,
          height: 42,
          decoration: const BoxDecoration(color: green, shape: BoxShape.circle),
          child: const Icon(Icons.call_rounded, color: Colors.white, size: 21),
        ),
      ],
    ),
  );
}
