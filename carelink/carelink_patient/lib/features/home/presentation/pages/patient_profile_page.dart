import '../../../../core/network/auth_session.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/network/auth_actions.dart';
import '../../data/patient_account_service.dart';
import '../../domain/patient_account.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class PatientProfilePage extends StatefulWidget {
  const PatientProfilePage({super.key, this.showLogout = true});
  final bool showLogout;

  @override
  State<PatientProfilePage> createState() => _PatientProfilePageState();
}

class _PatientProfilePageState extends State<PatientProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  String _gender = '', _blood = '';
  final _height = TextEditingController();
  final _weight = TextEditingController();
  PatientAccount? _account;
  DateTime? _birthDate;
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final account = await PatientAccountService.fetchAccount();
      if (!mounted) return;
      _name.text = account.displayName;
      _email.text = account.email;
      _phone.text = account.phoneNumber;
      _height.text = account.heightCm?.toString() ?? '';
      _weight.text = account.weightKg?.toString() ?? '';
      setState(() {
        _account = account;
        _birthDate = account.dateOfBirth;
        _gender = account.gender;
        _blood = account.bloodGroup;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final first = DateTime(1900);
    final initial = _birthDate ?? now;
    final chosen = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) || initial.isAfter(now)
          ? now
          : initial,
      firstDate: first,
      lastDate: now,
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Select date of birth',
    );
    if (mounted && chosen != null) setState(() => _birthDate = chosen);
  }

  String? _validateMeasure(String? raw, double min, double max, String unit) {
    final text = raw?.trim() ?? '';
    if (text.isEmpty) return null;
    final value = double.tryParse(text);
    if (value == null || !value.isFinite || value < min || value > max) {
      return 'Enter a value between $min and $max $unit.';
    }
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(text)) {
      return 'Enter a number with up to two decimal places.';
    }
    return null;
  }

  String? _dateJson(DateTime? date) {
    if (date == null) return null;
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-${two(date.day)}';
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await PatientAccountService.updateHealth({
        'full_name': _name.text.trim(),
        if (_email.text.trim().isNotEmpty) 'email': _email.text.trim(),
        'phone_number': _phone.text.trim(),
        'gender': _gender,
        'blood_group': _blood,
        'date_of_birth': _dateJson(_birthDate),
        'height_cm': _height.text.trim().isEmpty ? null : _height.text.trim(),
        'weight_kg': _weight.text.trim().isEmpty ? null : _weight.text.trim(),
      });
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final account = _account;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: CareLinkAppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: navy,
          title: const Text(
            'Personal Information',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            if (widget.showLogout)
              IconButton(
                onPressed: _saving ? null : () => signOut(context),
                tooltip: 'Log out',
                icon: const Icon(Icons.logout),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: _loading
                  ? const CareLinkSkeleton()
                  : account == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(_error ?? 'Could not load profile.'),
                        ),
                        TextButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    )
                  : Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          const CircleAvatar(
                            radius: 34,
                            backgroundColor: mint,
                            child: Icon(
                              Icons.person_rounded,
                              size: 40,
                              color: green,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            account.displayName,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: navy,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            AuthSession.familyMode ? 'Family profile' : account.username,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: muted),
                          ),
                          const SizedBox(height: 24),
                          TextFormField(
                            controller: _name,
                            enabled: !_saving,
                            decoration: const InputDecoration(
                              labelText: 'Full name',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? 'Enter your name.'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _email,
                            enabled: !_saving,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: 'Email address',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phone,
                            enabled: !_saving,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone number (+880...)',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue:
                                const [
                                  '',
                                  'Female',
                                  'Male',
                                  'Other',
                                  'Prefer not to say',
                                ].contains(_gender)
                                ? _gender
                                : '',
                            decoration: const InputDecoration(
                              labelText: 'Gender',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            items:
                                const [
                                      '',
                                      'Female',
                                      'Male',
                                      'Other',
                                      'Prefer not to say',
                                    ]
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(
                                          v.isEmpty ? 'Not specified' : v,
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: _saving
                                ? null
                                : (v) => setState(() => _gender = v ?? ''),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue:
                                const [
                                  '',
                                  'A+',
                                  'A-',
                                  'B+',
                                  'B-',
                                  'AB+',
                                  'AB-',
                                  'O+',
                                  'O-',
                                  'Unknown',
                                ].contains(_blood)
                                ? _blood
                                : '',
                            decoration: const InputDecoration(
                              labelText: 'Blood group',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            items:
                                const [
                                      '',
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
                                    .map(
                                      (v) => DropdownMenuItem(
                                        value: v,
                                        child: Text(
                                          v.isEmpty ? 'Not specified' : v,
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: _saving
                                ? null
                                : (v) => setState(() => _blood = v ?? ''),
                          ),
                          const SizedBox(height: 24),
                          const Text(
                            'Health information',
                            style: TextStyle(
                              color: navy,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Enter your current measurements and date of birth. Age and BMI are calculated automatically.',
                            style: TextStyle(color: muted),
                          ),
                          const SizedBox(height: 18),
                          InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Date of birth',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: _saving ? null : _pickDate,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Text(
                                        _birthDate == null
                                            ? 'Select date'
                                            : MaterialLocalizations.of(
                                                context,
                                              ).formatMediumDate(_birthDate!),
                                      ),
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Select date of birth',
                                  onPressed: _saving ? null : _pickDate,
                                  icon: const Icon(
                                    Icons.calendar_today_outlined,
                                    color: green,
                                  ),
                                ),
                                if (_birthDate != null)
                                  IconButton(
                                    tooltip: 'Clear date of birth',
                                    onPressed: _saving
                                        ? null
                                        : () =>
                                              setState(() => _birthDate = null),
                                    icon: const Icon(Icons.close),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _height,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Height',
                              suffixText: 'cm',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            validator: (value) =>
                                _validateMeasure(value, 20, 300, 'cm'),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _weight,
                            enabled: !_saving,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Weight',
                              suffixText: 'kg',
                              border: OutlineInputBorder(),
                              filled: true,
                              fillColor: Colors.white,
                            ),
                            validator: (value) =>
                                _validateMeasure(value, 0.5, 700, 'kg'),
                          ),
                          const SizedBox(height: 16),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Text(
                                _error!,
                                style: const TextStyle(color: danger),
                              ),
                            ),
                          FilledButton(
                            onPressed: _saving ? null : _save,
                            style: FilledButton.styleFrom(
                              backgroundColor: green,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            child: Text(_saving ? 'Saving…' : 'Save profile'),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
