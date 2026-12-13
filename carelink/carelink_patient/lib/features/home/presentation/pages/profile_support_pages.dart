import '../../../my_medication/data/reminder_service.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/auth_session.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/theme/medication_feature_theme.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/admin_reply_card.dart';
import '../../../../core/utils/schedule_format.dart';
import '../../../../core/voice/emergency_contacts.dart';
import '../../../../core/voice/phone_caller.dart';
import '../../../../core/widgets/profile_switcher_sheet.dart';
import '../../../../core/widgets/carelink_skeleton.dart';
import '../../../../core/widgets/medical_document_viewer.dart';

const _profilePath = '/api/patient/profile/';
final _api = ApiClient();

String _display(Object? value) =>
    value == null || value.toString().trim().isEmpty ? '—' : value.toString();

Future<List<Map<String, dynamic>>> _rows(String endpoint) async {
  final data =
      await _api.get('$_profilePath$endpoint/') as Map<String, dynamic>;
  return (data['results'] as List)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
}

class ProfileHistoryPage extends StatefulWidget {
  const ProfileHistoryPage({super.key, required this.prescriptions});
  final bool prescriptions;
  @override
  State<ProfileHistoryPage> createState() => _ProfileHistoryPageState();
}

class _ProfileHistoryPageState extends State<ProfileHistoryPage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _deleting = false;
  String get _endpoint =>
      widget.prescriptions ? 'prescriptions' : 'appointments';
  @override
  void initState() {
    super.initState();
    _future = _rows(_endpoint);
  }

  void _refresh() => setState(() => _future = _rows(_endpoint));
  Future<void> _upload() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            const MedicationFeatureTheme(child: UploadPrescriptionPage()),
      ),
    );
    if (mounted) _refresh();
  }

  Future<void> _deletePrescription(Map<String, dynamic> row) async {
    if (_deleting) return;
    final epoch = AuthSession.generation;
    if (!await confirmMedicalDocumentDelete(context, 'prescription', prescription: true) || !mounted) return;
    if (AuthSession.generation != epoch) return;
    setState(() => _deleting = true);
    try {
      await _api.delete('/api/medication/prescriptions/${row['id']}/');
      if (mounted && AuthSession.generation == epoch) _refresh();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not delete prescription. Please retry.')));
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  Widget _row(Map<String, dynamic> row) {
    final created = DateTime.tryParse('${row['created_at']}')?.toLocal();
    final date = created == null
        ? ''
        : '${MaterialLocalizations.of(context).formatMediumDate(created)} · ${TimeOfDay.fromDateTime(created).format(context)}';
    final card = row['patient_card'] is Map
        ? row['patient_card'] as Map
        : const {};
    final meds = row['medicines'] is List ? row['medicines'] as List : const [];
    return Card(
      color: const Color(0xE5EAF9F1),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _display(row[widget.prescriptions ? 'filename' : 'doctor']),
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Status: ${_display(row['status'])}',
              style: const TextStyle(color: green, fontWeight: FontWeight.w600),
            ),
            if (widget.prescriptions) ...[
              Text('Uploaded: $date'),
              const SizedBox(height: 8),
              if (row['document_id'] == null)
                const Text('Original image unavailable (older record).', style: TextStyle(color: muted)),
              Wrap(spacing: 8, runSpacing: 4, children: [
                if (row['document_id'] != null)
                  OutlinedButton.icon(
                    onPressed: _deleting ? null : () => openMedicalDocument(context,
                        row['document_id'] as int, 'Prescription'),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('View original'),
                  ),
                TextButton.icon(
                  onPressed: _deleting ? null : () => _deletePrescription(row),
                  icon: const Icon(Icons.delete_outline, color: danger),
                  label: const Text('Delete', style: TextStyle(color: danger)),
                ),
              ]),
              if (meds.isNotEmpty) ...[
                const SizedBox(height: 10),
                const Text(
                  'Saved medicines',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                for (final medicine in meds)
                  Text(
                    '${_display(medicine['name'])} ${_display(medicine['strength'])}',
                  ),
              ],
            ] else ...[
              if (card['specialty'] != null) Text(_display(card['specialty'])),
              if (card['hospital'] != null) Text(_display(card['hospital'])),
              Text(
                'Schedule: every ${_display(row['day_of_week'] ?? card['day_of_week'])} · ${clock12('${row['time'] ?? card['time'] ?? card['appointment_time'] ?? ''}')}',
              ),
              Text('Booked: $date'),
              Text(
                'Consultation: ${(row['consultation_type'] ?? card['mode'] ?? card['consultation_type']) == 'video' ? 'Video call' : 'In-clinic visit'}',
              ),
            ],
            AdminReplyCard(
              message: row['admin_message'] as String?,
              meetingLink: row['meeting_link'] as String?,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: Text(widget.prescriptions ? 'My Prescriptions' : 'Appointments'),
      foregroundColor: navy,
      backgroundColor: Colors.transparent,
      actions: [
        IconButton(
          onPressed: _refresh,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh',
        ),
      ],
    ),
    floatingActionButton: widget.prescriptions
        ? FloatingActionButton.extended(
            onPressed: _upload,
            icon: const Icon(Icons.add),
            label: const Text('Upload prescription'),
          )
        : null,
    body: SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const CareLinkSkeleton();
          }
          if (snapshot.hasError) {
            return _retry(snapshot.error.toString(), _refresh);
          }
          final items = snapshot.data ?? [];
          if (items.isEmpty) {
            return Center(
              child: Text(
                widget.prescriptions
                    ? 'No prescriptions yet.'
                    : 'No appointments yet.',
                style: const TextStyle(color: muted),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              Text(
                widget.prescriptions ? 'Your uploaded prescriptions' : 'Most recent records (up to 100)',
                style: const TextStyle(color: muted),
              ),
              const SizedBox(height: 8),
              ...items.map(_row),
            ],
          );
        },
      ),
    ),
  );
}

Widget _retry(String message, VoidCallback action) => Center(
  child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: danger),
        ),
        TextButton(onPressed: action, child: const Text('Retry')),
      ],
    ),
  ),
);

class FamilyCarePage extends StatefulWidget {
  const FamilyCarePage({super.key});
  @override
  State<FamilyCarePage> createState() => _FamilyCarePageState();
}

class _FamilyCarePageState extends State<FamilyCarePage> {
  late Future<List<Map<String, dynamic>>> _future;
  bool _switching = false;

  Future<void> _switch(Map<String, dynamic> member) async {
    if (_switching) return;
    setState(() => _switching = true);
    final generation = AuthSession.generation;
    try {
      final data = await _api.postJson('${_profilePath}family/${member['id']}/switch/', {}) as Map<String, dynamic>;
      if (!mounted || generation != AuthSession.generation) return;
      await AuthSession.markFamilySwitch();
      await ReminderService.clearAccountReminders();
      if (!mounted || generation != AuthSession.generation) return;
      AuthSession.useFamily(data);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _future = _rows('family');
  }

  void _refresh() => setState(() => _future = _rows('family'));
  Future<void> _edit([Map<String, dynamic>? member]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _FamilyEditor(member: member)),
    );
    if (mounted && changed == true) _refresh();
  }

  Future<void> _remove(Map<String, dynamic> member) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove family profile?'),
        content: Text(
          'Remove ${member['full_name']} from your family profiles?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    try {
      await _api.delete('${_profilePath}family/${member['id']}/');
      if (mounted) _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: const Text('Family Care Hub'),
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _switching ? null : () => _edit(),
      icon: const Icon(Icons.add),
      label: const Text('Add family member'),
    ),
    body: SafeArea(
      child: FutureBuilder<List<Map<String, dynamic>>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const CareLinkSkeleton();
          }
          if (snapshot.hasError) {
            return _retry(snapshot.error.toString(), _refresh);
          }
          final members = snapshot.data ?? [];
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              if (members.isNotEmpty)
                Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: ProfileSwitcherPanel(
                      key: ValueKey(members.length),
                      embedded: true,
                    ),
                  ),
                ),
              const Text(
                'Add family members you are authorized to care for. Switch to their profile to manage their separate health records, appointments and carts. Medication reminders on this device follow the active profile.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              if (members.isEmpty) const Text('No family members added yet.'),
              for (final member in members)
                Card(
                  color: const Color(0xE5EAF9F1),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                    ListTile(
                    contentPadding: const EdgeInsets.all(12),
                    leading: CircleAvatar(
                      backgroundColor: member['active'] == true ? green : mint,
                      child: Icon(
                        member['active'] == true ? Icons.how_to_reg_rounded : Icons.person_outline,
                        color: member['active'] == true ? Colors.white : green,
                      ),
                    ),
                    title: Text(
                      _display(member['full_name']),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: navy,
                      ),
                    ),
                    subtitle: Text(
                      '${_display(member['relationship'])}\nDate of birth: ${_display(member['date_of_birth'])}\nHeight: ${_display(member['height_cm'])} cm · Weight: ${_display(member['weight_kg'])} kg'
                      '${'${member['phone_number'] ?? ''}'.isEmpty ? '' : '\nPhone: ${member['phone_number']}${member['emergency_contact'] == false ? '' : ' · emergency contact'}'}',
                    ),
                    isThreeLine: true,
                    onTap: _switching ? null : () => _edit(member),
                    trailing: PopupMenuButton<String>(
                      enabled: !_switching,
                      onSelected: (choice) {
                        if (choice == 'switch') { _switch(member); }
                        if (choice == 'edit') { _edit(member); }
                        if (choice == 'remove') { _remove(member); }
                      },
                      itemBuilder: (_) => [
                        if (member['active'] != true) const PopupMenuItem(value: 'switch', child: Text('Switch to profile')),
                        const PopupMenuItem(value: 'edit', child: Text('Edit profile')),
                        if (member['linked'] != true) const PopupMenuItem(value: 'remove', child: Text('Remove profile')),
                      ],
                    ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: member['active'] == true
                                ? OutlinedButton.icon(
                                    onPressed: null,
                                    icon: const Icon(Icons.check_circle_rounded),
                                    label: const Text('Active profile'),
                                  )
                                : FilledButton.icon(
                                    onPressed: _switching ? null : () => _switch(member),
                                    icon: const Icon(Icons.switch_account_outlined),
                                    label: const Text('Switch to profile'),
                                  ),
                          ),
                          if ('${member['phone_number'] ?? ''}'.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: () => PhoneCaller.call('${member['phone_number']}'),
                              icon: const Icon(Icons.call_rounded),
                              label: const Text('Call'),
                            ),
                          ],
                        ],
                      ),
                    ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _FamilyEditor extends StatefulWidget {
  const _FamilyEditor({this.member});
  final Map<String, dynamic>? member;
  @override
  State<_FamilyEditor> createState() => _FamilyEditorState();
}

class _FamilyEditorState extends State<_FamilyEditor> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _relation, _height, _weight, _phone;
  bool _emergency = true;
  DateTime? _dob;
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final m = widget.member ?? {};
    _name = TextEditingController(text: m['full_name']?.toString() ?? '');
    _relation = TextEditingController(
      text: m['relationship']?.toString() ?? '',
    );
    _height = TextEditingController(text: m['height_cm']?.toString() ?? '');
    _weight = TextEditingController(text: m['weight_kg']?.toString() ?? '');
    _phone = TextEditingController(text: m['phone_number']?.toString() ?? '');
    _emergency = m['emergency_contact'] != false;
    _dob = DateTime.tryParse('${m['date_of_birth']}');
  }

  @override
  void dispose() {
    for (final c in [_name, _relation, _height, _weight, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _date() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dob ?? now,
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (mounted && d != null) setState(() => _dob = d);
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final data = <String, dynamic>{
      'full_name': _name.text.trim(),
      'relationship': _relation.text.trim(),
      'date_of_birth': _dob?.toIso8601String().split('T').first,
      'height_cm': _height.text.trim().isEmpty ? null : _height.text.trim(),
      'weight_kg': _weight.text.trim().isEmpty ? null : _weight.text.trim(),
      'phone_number': _phone.text.trim(),
      'emergency_contact': _emergency,
    };
    try {
      if (widget.member == null) {
        await _api.postJson('${_profilePath}family/', data);
      } else {
        await _api.patchJson(
          '${_profilePath}family/${widget.member!['id']}/',
          data,
        );
      }
      EmergencyContacts.invalidate();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool number = false,
    int? max,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: c,
      enabled: !_busy,
      maxLength: max,
      keyboardType: number
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      validator: number
          ? null
          : (v) => v == null || v.trim().isEmpty ? 'Required' : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: Text(
        widget.member == null ? 'Add family member' : 'Edit family member',
      ),
    ),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _field(_name, 'Full name', max: 150),
            _field(_relation, 'Relationship', max: 40),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today),
              title: Text(
                _dob == null
                    ? 'Date of birth (optional)'
                    : MaterialLocalizations.of(context).formatMediumDate(_dob!),
              ),
              onTap: _busy ? null : _date,
              trailing: _dob == null
                  ? null
                  : IconButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _dob = null),
                      icon: const Icon(Icons.clear),
                    ),
            ),
            const SizedBox(height: 10),
            _field(_height, 'Height (cm, optional)', number: true),
            _field(_weight, 'Weight (kg, optional)', number: true),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: TextFormField(
                controller: _phone,
                enabled: !_busy,
                maxLength: 20,
                keyboardType: TextInputType.phone,
                validator: (v) {
                  final value = (v ?? '').replaceAll(RegExp(r'[\s().-]'), '');
                  if (value.isEmpty) return null;
                  return RegExp(r'^\+?\d{5,15}$').hasMatch(value)
                      ? null
                      : 'Enter a valid phone number, e.g. 01712345678';
                },
                decoration: const InputDecoration(
                  labelText: 'Phone number (for emergencies, optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                  border: OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.white,
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _emergency,
              onChanged: _busy ? null : (v) => setState(() => _emergency = v),
              title: const Text('Emergency contact'),
              subtitle: const Text(
                'Show this number with 999 in emergencies so you can call in one tap.',
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: danger)),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Saving…' : 'Save profile'),
            ),
          ],
        ),
      ),
    ),
  );
}

class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});
  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  final _form = GlobalKey<FormState>();
  final _current = TextEditingController(),
      _new = TextEditingController(),
      _confirm = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _api.postJson('${_profilePath}password/', {
        'current_password': _current.text,
        'password': _new.text,
        'confirm_password': _confirm.text,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password changed. Sign in again.')),
        );
      }
      await AuthSession.clear();
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _password(TextEditingController c, String label) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: c,
      enabled: !_busy,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      validator: (v) => v == null || v.isEmpty ? 'Required' : null,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(title: const Text('Account and Security')),
    body: SafeArea(
      child: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Change password',
              style: TextStyle(
                color: navy,
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Use at least 8 characters, including uppercase, lowercase, a number and a special character. Changing your password signs out all active sessions.',
            ),
            const SizedBox(height: 20),
            _password(_current, 'Current password'),
            _password(_new, 'New password'),
            _password(_confirm, 'Confirm new password'),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: danger)),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Updating…' : 'Change password'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Keep your recovery code private. If you forget your password, use Forgot Password on the login screen.',
              style: TextStyle(color: muted),
            ),
          ],
        ),
      ),
    ),
  );
}

class ProfileInformationPage extends StatelessWidget {
  const ProfileInformationPage({super.key, required this.about});
  final bool about;
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(title: Text(about ? 'About' : 'Help and Support')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: about
            ? [
                Image.asset(
                  'assets/images/carelink_logo.png',
                  height: 90,
                  errorBuilder: (_, _, _) => const Text(
                    'CareLink',
                    style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your health. Our priority.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: green,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'CareLink brings doctor appointment requests, medicine management, diagnostic bookings, lab results and AI-assisted health information into one application.',
                ),
                const SizedBox(height: 14),
                const Text(
                  'AI information does not replace professional medical advice. Payment recording is not confirmation that money has been collected. In an emergency, seek immediate local medical assistance.',
                ),
              ]
            : [
                const Text(
                  'Frequently asked questions',
                  style: TextStyle(
                    color: navy,
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const ExpansionTile(
                  title: Text('How do I update my health details?'),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Open Personal Information and save your current measurements. BMI and age are calculated by CareLink.',
                      ),
                    ),
                  ],
                ),
                const ExpansionTile(
                  title: Text('Where can I find test reports?'),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Open Health Records to see your diagnostic bookings and available reports.',
                      ),
                    ),
                  ],
                ),
                const ExpansionTile(
                  title: Text('How do I recover my password?'),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Use Forgot Password on the login screen and the private recovery code saved when your account was created.',
                      ),
                    ),
                  ],
                ),
                const ExpansionTile(
                  title: Text('Why is the server taking time to answer?'),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Check your internet connection and retry. The hosting service may need to wake up after inactivity.',
                      ),
                    ),
                  ],
                ),
              ],
      ),
    ),
  );
}
