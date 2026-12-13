part of '../authentication.dart';

String? _required(String? v) =>
    (v == null || v.trim().isEmpty) ? 'This field is required.' : null;
String? _email(String? v) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '')
    ? null
    : 'Enter a valid email.';
String? _password(String? v) {
  final s = v ?? '';
  return s.length >= 8 &&
          s.length <= 128 &&
          RegExp(r'[A-Z]').hasMatch(s) &&
          RegExp(r'[a-z]').hasMatch(s) &&
          RegExp(r'\d').hasMatch(s) &&
          RegExp(r'[^\w\s]').hasMatch(s)
      ? null
      : 'Use 8+ characters, upper/lowercase, a number and a symbol.';
}

String _date(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
String? _measure(String? raw, double minimum, double maximum) {
  final value = double.tryParse(raw?.trim() ?? '');
  return value != null &&
          value.isFinite &&
          value >= minimum &&
          value <= maximum &&
          RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(raw!.trim())
      ? null
      : 'Enter $minimum–$maximum.';
}

void _open(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

class _AuthFrame extends StatelessWidget {
  const _AuthFrame({required this.children, this.back = false});
  final List<Widget> children;
  final bool back;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEAFBF5), Color(0xFFF6FFFC), Color(0xFFC9F4E7)],
        ),
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(decoration: BoxDecoration(
                image: DecorationImage(image: AssetImage('assets/images/carelink_botanical_bg.png'), fit: BoxFit.cover),
              )),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 14, 28, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (back)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: IconButton(
                            onPressed: () => Navigator.maybePop(context),
                            icon: const Icon(Icons.arrow_back, color: green),
                          ),
                        ),
                      const SizedBox(height: 18),
                      Center(
                        child: Image.asset(
                          'assets/images/carelink_logo.png',
                          width: 236,
                          height: 80,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => const Text(
                            'CareLink',
                            style: TextStyle(
                              fontSize: 40,
                              color: green,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                      const Text(
                        'YOUR HEALTH. OUR PRIORITY.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: navy,
                          letterSpacing: 2.1,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 22),
                      GlassCard(
                        radius: 28,
                        padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _heading(String text, String subtitle, {bool serif = false}) => Column(
  children: [
    Text(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: tealDeep,
        fontSize: serif ? 40 : 28,
        fontWeight: FontWeight.w800,
        height: 1.03,
        fontFamily: serif ? 'serif' : null,
      ),
    ),
    const SizedBox(height: 12),
    Text(
      subtitle,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 15, color: muted, height: 1.4),
    ),
    const SizedBox(height: 24),
  ],
);
Widget _button(String text, VoidCallback? action, {bool busy = false}) =>
    GradientButton(
      label: text,
      onPressed: action,
      busy: busy,
      trailingArrow: true,
    );
InputDecoration _decoration(
  String label,
  IconData icon, {
  Widget? suffix,
  String? suffixText,
}) => InputDecoration(
  labelText: label,
  prefixIcon: Icon(icon, color: _deep),
  suffixIcon: suffix,
  suffixText: suffixText,
  filled: true,
  fillColor: Colors.white,
  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: Color(0xFF89A59E)),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: Color(0xFFB0C4BE)),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: green, width: 1.5),
  ),
);
Widget _error(String? error) =>
    error == null ? const SizedBox.shrink() : _ErrorBanner(message: error);
Widget _field(
  TextEditingController controller,
  String label,
  IconData icon, {
  String? Function(String?)? validator,
  TextInputType? keyboardType,
  String? unit,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: TextFormField(
    controller: controller,
    keyboardType: keyboardType,
    validator: validator ?? _required,
    decoration: _decoration(label, icon, suffixText: unit),
  ),
);

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.controller,
    this.label = 'Password',
    this.validator,
  });
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _hide = true;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: widget.controller,
      obscureText: _hide,
      enableSuggestions: false,
      autocorrect: false,
      validator: widget.validator ?? _required,
      decoration: _decoration(
        widget.label,
        Icons.lock_outline,
        suffix: IconButton(
          tooltip: _hide ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _hide = !_hide),
          icon: Icon(
            _hide ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: navy,
          ),
        ),
      ),
    ),
  );
}
