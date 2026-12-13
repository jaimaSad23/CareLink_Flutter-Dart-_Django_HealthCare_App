part of '../authentication.dart';

class RegistrationSuccessPage extends StatefulWidget {
  const RegistrationSuccessPage({super.key});
  @override
  State<RegistrationSuccessPage> createState() =>
      _RegistrationSuccessPageState();
}

class _RegistrationSuccessPageState extends State<RegistrationSuccessPage> {
  Map<String, dynamic> get _result => AuthSession.registration ?? {};
  PatientAccount? _account;
  bool _savedCode = false;
  String? _message;
  Future<void> _edit() async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const PatientProfilePage(showLogout: false),
      ),
    );
    try {
      final account = await PatientAccountService.fetchAccount();
      if (mounted) setState(() => _account = account);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    }
  }

  Widget _item(IconData icon, String label, Object? value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Icon(icon, size: 19, color: navy),
        const SizedBox(width: 9),
        Expanded(
          child: Text(label, style: const TextStyle(color: muted)),
        ),
        const SizedBox(width: 8),
        Flexible(
          flex: 2,
          child: Text(
            value?.toString() ?? '—',
            style: const TextStyle(color: navy, fontWeight: FontWeight.w600),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) {
    final p = (_result['profile'] as Map?) ?? {};
    final a = _account;
    final code = _result['recovery_code']?.toString() ?? '';
    return _AuthFrame(
      children: [
        const Center(
          child: CircleAvatar(
            radius: 49,
            backgroundColor: _soft,
            child: Icon(Icons.verified_user_rounded, color: green, size: 60),
          ),
        ),
        const SizedBox(height: 20),
        _heading(
          'Account Created\nSuccessfully!',
          'Welcome to CareLink! Your account has been created and you’re all set to start your health journey.',
        ),
        Card(
          color: const Color(0xE5EAF9F1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Icons.person, color: green),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Your Submitted Information',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: navy,
                        ),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _edit,
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('Edit'),
                    ),
                  ],
                ),
                const Divider(),
                _item(
                  Icons.person_outline,
                  'Full Name',
                  a?.displayName ?? p['display_name'],
                ),
                _item(
                  Icons.mail_outline,
                  'Email Address',
                  a?.email ?? p['email'],
                ),
                _item(
                  Icons.phone_outlined,
                  'Phone Number',
                  a?.phoneNumber ?? p['phone_number'],
                ),
                _item(
                  Icons.cake_outlined,
                  'Date of Birth',
                  a?.dateOfBirth == null
                      ? p['date_of_birth']
                      : _date(a!.dateOfBirth!),
                ),
                _item(Icons.person_outline, 'Gender', a?.gender ?? p['gender']),
                _item(
                  Icons.straighten,
                  'Height',
                  '${a?.heightCm ?? p['height_cm'] ?? '—'} cm',
                ),
                _item(
                  Icons.monitor_weight_outlined,
                  'Weight',
                  '${a?.weightKg ?? p['weight_kg'] ?? '—'} kg',
                ),
                _item(
                  Icons.water_drop_outlined,
                  'Blood Group',
                  a?.bloodGroup ?? p['blood_group'],
                ),
                const Divider(),
                Row(
                  children: [
                    Expanded(
                      child: Card(
                        color: _soft,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              const Text('Your BMI'),
                              Text(
                                '${a?.bmi ?? p['bmi'] ?? '—'}',
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                  color: navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Card(
                        color: _soft,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              const Text('Your Age'),
                              Text(
                                '${a?.age ?? p['age'] ?? '—'} years',
                                style: const TextStyle(
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                  color: navy,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          color: const Color(0xE5EAF9F1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Save your recovery code',
                  style: TextStyle(fontWeight: FontWeight.bold, color: navy),
                ),
                const SizedBox(height: 8),
                const Text(
                  'This code is shown only now. Store it privately to reset a forgotten password.',
                ),
                const SizedBox(height: 8),
                SelectableText(
                  code,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                ),
                TextButton.icon(
                  onPressed: () => Clipboard.setData(ClipboardData(text: code)),
                  icon: const Icon(Icons.copy),
                  label: const Text('Copy code'),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _savedCode,
                  onChanged: (v) => setState(() => _savedCode = v ?? false),
                  title: const Text('I have saved my recovery code'),
                ),
              ],
            ),
          ),
        ),
        _error(_message),
        const SizedBox(height: 16),
        _button(
          'Continue to CareLink',
          _savedCode ? AuthSession.completeRegistration : null,
        ),
      ],
    );
  }
}
