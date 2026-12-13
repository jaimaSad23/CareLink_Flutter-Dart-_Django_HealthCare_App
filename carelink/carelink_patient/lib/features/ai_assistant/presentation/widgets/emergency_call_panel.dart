import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/emergency_contacts.dart';
import '../../../../core/voice/phone_caller.dart';
import '../../../home/presentation/pages/profile_support_pages.dart';

const _red = Color(0xFFB42318);

/// Emergency options: a big Call 999 button and the family numbers saved in
/// the Family Care Hub, each one tap to ring.
///
/// With [autoCall], 999 is called automatically after a short countdown the
/// patient can cancel (used for life-threatening messages).
class EmergencyCallPanel extends StatefulWidget {
  const EmergencyCallPanel({
    super.key,
    required this.onCall999,
    this.onDismiss,
    this.autoCall = false,
    this.title = 'Emergency help',
    this.message,
  });

  final Future<void> Function() onCall999;
  final VoidCallback? onDismiss;
  final bool autoCall;
  final String title;
  final String? message;

  @override
  State<EmergencyCallPanel> createState() => _EmergencyCallPanelState();
}

class _EmergencyCallPanelState extends State<EmergencyCallPanel> {
  static const _countdownFrom = 5;
  late Future<List<EmergencyContact>> _contacts = EmergencyContacts.load();
  Timer? _timer;
  int? _secondsLeft;
  String? _calling;

  @override
  void initState() {
    super.initState();
    if (widget.autoCall) _startCountdown();
  }

  @override
  void didUpdateWidget(covariant EmergencyCallPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoCall && !oldWidget.autoCall) _startCountdown();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = _countdownFrom);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final left = (_secondsLeft ?? 0) - 1;
      if (left <= 0) {
        timer.cancel();
        setState(() => _secondsLeft = null);
        _call999();
      } else {
        setState(() => _secondsLeft = left);
      }
    });
  }

  void _cancelCountdown() {
    _timer?.cancel();
    setState(() => _secondsLeft = null);
  }

  Future<void> _call999() async {
    _timer?.cancel();
    if (_secondsLeft != null) setState(() => _secondsLeft = null);
    await widget.onCall999();
  }

  Future<void> _callContact(EmergencyContact contact) async {
    _cancelCountdownIfRunning();
    setState(() => _calling = contact.id);
    final ok = await PhoneCaller.call(contact.phone);
    if (!mounted) return;
    setState(() => _calling = null);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not call ${contact.name}. Dial ${contact.phone} from your phone app.')),
      );
    }
  }

  void _cancelCountdownIfRunning() {
    if (_secondsLeft != null) _cancelCountdown();
  }

  Future<void> _openFamily() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const FamilyCarePage()),
    );
    EmergencyContacts.invalidate();
    if (mounted) setState(() => _contacts = EmergencyContacts.load(refresh: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final counting = _secondsLeft != null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF4C7C0)),
        boxShadow: [
          BoxShadow(
            color: _red.withValues(alpha: .12),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.emergency_rounded, color: _red),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  widget.title,
                  style: const TextStyle(
                    color: _red,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
              if (widget.onDismiss != null)
                IconButton(
                  tooltip: 'Close emergency options',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    _timer?.cancel();
                    widget.onDismiss!();
                  },
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
            ],
          ),
          if (widget.message != null)
            Padding(
              padding: const EdgeInsets.only(right: 6, bottom: 8),
              child: Text(
                widget.message!,
                style: const TextStyle(color: navy, fontSize: 13, height: 1.35),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _red,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              onPressed: _call999,
              icon: const Icon(Icons.phone_in_talk_rounded),
              label: Text(
                counting
                    ? 'Calling 999 in $_secondsLeft… tap to call now'
                    : 'Call 999 now',
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 6, top: 6),
            child: Text(
              'Your phone opens its dialer with 999 already entered — press the green call button. '
              'Android and iOS do not allow any app to start a 999 call by itself. Family numbers below ring directly.',
              style: TextStyle(color: muted, fontSize: 11.5, height: 1.35),
            ),
          ),
          if (counting)
            Padding(
              padding: const EdgeInsets.only(right: 6, top: 4),
              child: TextButton(
                onPressed: _cancelCountdown,
                child: const Text('Cancel automatic call'),
              ),
            ),
          FutureBuilder<List<EmergencyContact>>(
            future: _contacts,
            builder: (context, snapshot) {
              final contacts = snapshot.data ?? const <EmergencyContact>[];
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: LinearProgressIndicator(minHeight: 2),
                );
              }
              if (contacts.isEmpty) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _openFamily,
                    icon: const Icon(Icons.group_add_outlined, size: 18),
                    label: const Text('Add family phone numbers for emergencies'),
                  ),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 10, bottom: 4),
                    child: Text(
                      'Call family',
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  for (final contact in contacts)
                    ListTile(
                      dense: true,
                      contentPadding: const EdgeInsets.only(right: 4),
                      leading: const CircleAvatar(
                        radius: 18,
                        backgroundColor: mint,
                        child: Icon(Icons.person_rounded, color: green, size: 20),
                      ),
                      title: Text(
                        contact.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: navy,
                        ),
                      ),
                      subtitle: Text('${contact.relationship} · ${contact.phone}'),
                      onTap: _calling == null ? () => _callContact(contact) : null,
                      trailing: IconButton.filled(
                        tooltip: 'Call ${contact.name}',
                        style: IconButton.styleFrom(
                          backgroundColor: green,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _calling == null
                            ? () => _callContact(contact)
                            : null,
                        icon: _calling == contact.id
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.call_rounded),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
