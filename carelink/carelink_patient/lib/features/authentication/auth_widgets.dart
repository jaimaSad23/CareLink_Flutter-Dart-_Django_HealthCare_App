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

class _BotanicalPainter extends CustomPainter {
  const _BotanicalPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final wave = Path()
      ..moveTo(0, h * .79)
      ..cubicTo(w * .3, h * .95, w * .67, h * .87, w, h * .98)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()..color = const Color(0xFFB6F0E2).withValues(alpha: .5),
    );
    final wave2 = Path()
      ..moveTo(0, h * .88)
      ..cubicTo(w * .36, h, w * .7, h * .8, w, h * .9)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave2,
      Paint()..color = const Color(0xFF7FDCBF).withValues(alpha: .2),
    );
    final line = Path()
      ..moveTo(w * .68, 0)
      ..quadraticBezierTo(w * .79, h * .08, w * .91, h * .105)
      ..quadraticBezierTo(w * .99, h * .14, w, h * .2);
    canvas.drawPath(
      line,
      Paint()
        ..color = const Color(0xFFB7A47B).withValues(alpha: .5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    void branch(Offset start, double angle, double scale) {
      canvas.save();
      canvas.translate(start.dx, start.dy);
      canvas.rotate(angle);
      canvas.scale(scale);
      canvas.drawLine(
        Offset.zero,
        const Offset(0, -135),
        Paint()
          ..color = const Color(0xFF619C86).withValues(alpha: .30)
          ..strokeWidth = 1.6,
      );
      for (var i = 0; i < 5; i++) {
        final y = -12.0 - i * 24;
        final side = i.isEven ? 1.0 : -1.0;
        final leaf = Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(side * 45, y - 35, side * 51, y - 49)
          ..quadraticBezierTo(side * 12, y - 52, 0, y)
          ..close();
        canvas.drawPath(
          leaf,
          Paint()
            ..shader = LinearGradient(
              colors: [
                const Color(0xFF087D62).withValues(alpha: .22),
                const Color(0xFFB8E5D1).withValues(alpha: .1),
              ],
            ).createShader(Rect.fromLTRB(-55, y - 55, 55, y)),
        );
      }
      canvas.restore();
    }

    branch(Offset(0, h * .27), -.25, 1.1);
    branch(Offset(w, h * .97), .7, 1.3);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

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
              child: CustomPaint(painter: _BotanicalPainter()),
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
                      const SizedBox(height: 28),
                      ...children,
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
        color: _deep,
        fontSize: serif ? 47 : 33,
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
    DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(40),
        gradient: LinearGradient(
          colors: action == null
              ? [const Color(0xFF91ABA4), const Color(0xFF91ABA4)]
              : const [Color(0xFF005B56), Color(0xFF006C61), Color(0xFF004D47)],
        ),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: .18),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(40),
          onTap: busy ? null : action,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            child: Row(
              children: [
                const SizedBox(width: 36),
                Expanded(
                  child: Center(
                    child: busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            text,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Color(0xFF159B8A),
                  child: Icon(
                    Icons.arrow_forward,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
  fillColor: Colors.white.withValues(alpha: .93),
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
Widget _error(String? error) => error == null
    ? const SizedBox.shrink()
    : Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          error,
          style: const TextStyle(color: danger),
          textAlign: TextAlign.center,
        ),
      );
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
