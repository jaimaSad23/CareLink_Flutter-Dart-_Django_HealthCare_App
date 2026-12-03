part of '../authentication.dart';

class RegistrationCredentialsPage extends StatefulWidget {
  const RegistrationCredentialsPage({super.key, required this.details});
  final Map<String, dynamic> details;
  @override
  State<RegistrationCredentialsPage> createState() =>
      _RegistrationCredentialsPageState();
}

class _RegistrationCredentialsPageState
    extends State<RegistrationCredentialsPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController(),
      _pass = TextEditingController(),
      _confirm = TextEditingController();
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    for (final c in [_username, _pass, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _api.postJson('/api/auth/register/', {
        ...widget.details,
        'username': _username.text.trim().toLowerCase(),
        'password': _pass.text,
        'confirm_password': _confirm.text,
      }) as Map<String, dynamic>;
      if (!mounted) return;
      await AuthSession.begin(data, newAccount: true);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: _AuthFrame(
      back: true,
      children: [
        _heading(
          'Secure Your\nPatient Account',
          'Set up your login details to protect your account and complete your CareLink registration.',
        ),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _field(
                _username,
                'Username',
                Icons.person_outline,
                validator: (v) =>
                    RegExp(r'^[a-zA-Z0-9_.-]{3,30}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Use 3–30 letters, numbers, dots, underscores or hyphens.',
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Choose a unique username that is easy to remember.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
              _PasswordField(controller: _pass, validator: _password),
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'At least 8 characters, including uppercase, lowercase, a number and a symbol.',
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
              _PasswordField(
                controller: _confirm,
                label: 'Confirm Password',
                validator: (v) =>
                    v == _pass.text ? null : 'Passwords do not match.',
              ),
              Card(
                color: _soft,
                child: const Padding(
                  padding: EdgeInsets.all(16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.shield_outlined, color: green),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Account recovery\nA unique recovery code is created when you register. Save it somewhere safe. You will need it if you forget your password.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _error(_message),
              _button('Create Account', _create, busy: _busy),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => Navigator.of(context).popUntil((r) => r.isFirst),
                child: const Text('Already have an account? Log In'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
