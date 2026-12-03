part of '../authentication.dart';

class RegistrationDetailsPage extends StatefulWidget {
  const RegistrationDetailsPage({super.key});
  @override
  State<RegistrationDetailsPage> createState() =>
      _RegistrationDetailsPageState();
}

class _RegistrationDetailsPageState extends State<RegistrationDetailsPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _mail = TextEditingController(),
      _phone = TextEditingController(),
      _height = TextEditingController(),
      _weight = TextEditingController();
  DateTime? _dob;
  String? _gender, _blood;
  String _country = '+880';
  bool _consent = false;
  String? _errorText;
  @override
  void dispose() {
    for (final c in [_name, _mail, _phone, _height, _weight]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _datePick() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 18),
      firstDate: DateTime(1900),
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
    );
    if (mounted && date != null) setState(() => _dob = date);
  }

  String _number() {
    final text = _phone.text.replaceAll(RegExp(r'[\s()-]'), '');
    return text.startsWith('+')
        ? text
        : '$_country${text.replaceFirst(RegExp(r'^0+'), '')}';
  }

  void _next() {
    if (!_form.currentState!.validate()) return;
    if (_dob == null || !_consent) {
      setState(
        () => _errorText = _dob == null
            ? 'Select your date of birth.'
            : 'Please agree to the account data-use notice.',
      );
      return;
    }
    _open(
      context,
      RegistrationCredentialsPage(
        details: {
          'full_name': _name.text.trim(),
          'email': _mail.text.trim(),
          'phone_number': _number(),
          'date_of_birth': _date(_dob!),
          'gender': _gender,
          'height_cm': _height.text.trim(),
          'weight_kg': _weight.text.trim(),
          'blood_group': _blood,
          'consent': true,
        },
      ),
    );
  }

  void _notice() => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Account data use'),
      content: const Text(
        'CareLink stores the personal and health information you enter to provide your account, bookings, medication management and health summary. Information you choose to submit to the AI assistant or prescription analysis is sent to the configured AI service. Do not enter another person’s data without permission. Use the service responsibly and contact the project administrator with privacy or account questions.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => _AuthFrame(
    back: true,
    children: [
      _heading(
        'Create Your\nPatient Account',
        'Your health journey starts here.\nCreate an account to access our services, manage your prescriptions and get health support.',
      ),
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(_name, 'Full Name', Icons.person_outline),
            _field(
              _mail,
              'Email Address',
              Icons.mail_outline,
              validator: _email,
              keyboardType: TextInputType.emailAddress,
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                validator: (_) =>
                    RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(_number())
                    ? null
                    : 'Enter a valid phone number.',
                decoration: _decoration(
                  'Phone Number',
                  Icons.phone_outlined,
                  suffix: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _country,
                      items: const ['+880', '+91', '+1', '+44', '+61']
                          .map(
                            (v) => DropdownMenuItem(value: v, child: Text(v)),
                          )
                          .toList(),
                      onChanged: (v) => setState(() => _country = v ?? '+880'),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                onTap: _datePick,
                child: InputDecorator(
                  decoration: _decoration(
                    'Date of Birth',
                    Icons.calendar_today_outlined,
                    suffix: const Icon(Icons.calendar_month_outlined),
                  ),
                  child: Text(_dob == null ? 'Select date' : _date(_dob!)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                initialValue: _gender,
                isExpanded: true,
                decoration: _decoration('Gender', Icons.person_outline),
                items: const ['Female', 'Male', 'Other', 'Prefer not to say']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                validator: _required,
                onChanged: (v) => setState(() => _gender = v),
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _field(
                    _height,
                    'Height',
                    Icons.straighten,
                    validator: (v) => _measure(v, 20, 300),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    unit: 'cm',
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    _weight,
                    'Weight',
                    Icons.monitor_weight_outlined,
                    validator: (v) => _measure(v, .5, 700),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    unit: 'kg',
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                initialValue: _blood,
                decoration: _decoration(
                  'Blood Group',
                  Icons.water_drop_outlined,
                ),
                items:
                    const [
                          'A+',
                          'A-',
                          'B+',
                          'B-',
                          'AB+',
                          'AB-',
                          'O+',
                          'O-',
                          'Unknown',
                        ]
                        .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                        .toList(),
                validator: _required,
                onChanged: (v) => setState(() => _blood = v),
              ),
            ),
            Row(
              children: [
                Checkbox(
                  value: _consent,
                  onChanged: (v) => setState(() => _consent = v ?? false),
                  activeColor: green,
                ),
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      const Text('I agree to the '),
                      TextButton(
                        onPressed: _notice,
                        child: const Text(
                          'account data-use notice',
                          style: TextStyle(
                            decoration: TextDecoration.underline,
                            color: green,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            _error(_errorText),
            const SizedBox(height: 8),
            _button('Proceed Next', _next),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
              child: const Text('Already have an account? Log In'),
            ),
          ],
        ),
      ),
    ],
  );
}
