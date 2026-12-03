part of '../authentication.dart';

class CareLinkLoginPage extends StatefulWidget {
  const CareLinkLoginPage({super.key, this.admin = false});
  final bool admin;
  @override
  State<CareLinkLoginPage> createState() => _CareLinkLoginPageState();
}

class _CareLinkLoginPageState extends State<CareLinkLoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController(), _pass = TextEditingController();
  bool _busy = false;
  String? _message;
  @override
  void dispose() {
    _username.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _api.postJson(
        '/api/auth/${widget.admin ? 'admin' : 'patient'}/login/',
        {'username': _username.text.trim(), 'password': _pass.text},
      ) as Map<String, dynamic>;
      if (!mounted) return;
      await AuthSession.begin(data);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthFrame(
    back: widget.admin,
    children: [
      const SizedBox(height: 22),
      _heading(
        widget.admin ? 'Admin Login' : 'Welcome!',
        widget.admin
            ? 'Sign in to your authorized CareLink administrator account.'
            : 'Log in to your CareLink account to continue your journey.',
        serif: !widget.admin,
      ),
      const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(width: 50, child: Divider(color: green)),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: Icon(Icons.favorite_border, color: green),
          ),
          SizedBox(width: 50, child: Divider(color: green)),
        ],
      ),
      const SizedBox(height: 20),
      Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _field(_username, 'Username', Icons.person_outline),
            _PasswordField(controller: _pass),
            if (!widget.admin)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => _open(context, const RecoveryPage()),
                  child: const Text(
                    'Forgot Password?',
                    style: TextStyle(
                      color: green,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            _error(_message),
            _button('Login', _login, busy: _busy),
            const SizedBox(height: 16),
          ],
        ),
      ),
      if (!widget.admin) ...[
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Don’t have an account? '),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _open(context, const RegistrationDetailsPage()),
              child: const Text(
                'Create an account',
                style: TextStyle(
                  decoration: TextDecoration.underline,
                  color: green,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _open(context, const CareLinkLoginPage(admin: true)),
          icon: const Icon(Icons.admin_panel_settings_outlined),
          label: const Text('Admin Login'),
        ),
      ] else
        const Text(
          'Administrator accounts are provided by CareLink. Contact your administrator for account recovery.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted),
        ),
    ],
  );
}
