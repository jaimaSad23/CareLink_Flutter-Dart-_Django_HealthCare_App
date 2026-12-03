part of '../authentication.dart';

class RecoveryPage extends StatefulWidget {
  const RecoveryPage({super.key});
  @override
  State<RecoveryPage> createState() => _RecoveryPageState();
}

class _RecoveryPageState extends State<RecoveryPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController(),
      _code = TextEditingController(),
      _pass = TextEditingController(),
      _confirm = TextEditingController();
  bool _busy = false;
  String? _message, _newCode;
  @override
  void dispose() {
    for (final c in [_username, _code, _pass, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _reset() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _api.postJson('/api/auth/recover/', {
        'username': _username.text.trim(),
        'recovery_code': _code.text.trim(),
        'password': _pass.text,
        'confirm_password': _confirm.text,
      }) as Map<String, dynamic>;
      if (mounted) setState(() => _newCode = data['recovery_code'] as String);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
    back: true,
    children: [
      _heading(
        _newCode == null ? 'Recover Your Account' : 'Password Updated',
        _newCode == null
            ? 'Enter the recovery code you saved when creating your account.'
            : 'Your old recovery code is no longer valid. Save this new one.',
      ),
      if (_newCode != null) ...[
        SelectableText(_newCode!, textAlign: TextAlign.center),
        TextButton.icon(
          onPressed: () => Clipboard.setData(ClipboardData(text: _newCode!)),
          icon: const Icon(Icons.copy),
          label: const Text('Copy new recovery code'),
        ),
        const SizedBox(height: 12),
        _button(
          'Return to Login',
          () => Navigator.of(context).popUntil((r) => r.isFirst),
        ),
      ] else
        Form(
          key: _form,
          child: Column(
            children: [
              _field(_username, 'Username', Icons.person_outline),
              _field(_code, 'Recovery Code', Icons.shield_outlined),
              _PasswordField(
                controller: _pass,
                label: 'New Password',
                validator: _password,
              ),
              _PasswordField(
                controller: _confirm,
                label: 'Confirm New Password',
                validator: (v) =>
                    v == _pass.text ? null : 'Passwords do not match.',
              ),
              _error(_message),
              _button('Reset Password', _reset, busy: _busy),
              const SizedBox(height: 16),
              const Text(
                'Lost your recovery code? Contact your CareLink administrator.',
                textAlign: TextAlign.center,
                style: TextStyle(color: muted),
              ),
            ],
          ),
        ),
    ],
  );
}
