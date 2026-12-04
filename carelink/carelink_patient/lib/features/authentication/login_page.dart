part of '../authentication.dart';

class CareLinkLoginPage extends StatefulWidget {
  const CareLinkLoginPage({super.key});
  @override
  State<CareLinkLoginPage> createState() => _CareLinkLoginPageState();
}

class _CareLinkLoginPageState extends State<CareLinkLoginPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false, _hide = true;
  String? _message;

  @override
  void dispose() {
    _username.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final data = await _api.postJson('/api/auth/login/', {
        'username': _username.text.trim(),
        'password': _pass.text,
      }, timeout: const Duration(seconds: 90)) as Map<String, dynamic>;
      if (!mounted) return;
      // The role comes from Django, not a client-selected account type.
      await AuthSession.begin(data);
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  InputDecoration _loginDecoration(
    String hint,
    IconData icon, {
    Widget? suffix,
  }) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: Color(0xFF87959E), fontSize: 16),
    prefixIcon: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Icon(icon, color: _deep, size: 24),
    ),
    suffixIcon: suffix,
    filled: true,
    fillColor: const Color(0xFFF4FAFA),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide.none,
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFF1FFFF)),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: green),
    ),
  );

  Widget _softField(Widget field) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: _deep.withValues(alpha: .11),
          blurRadius: 16,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: field,
  );

  Widget _loginButton() => Container(
    height: 54,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(32),
      gradient: const LinearGradient(
        colors: [
          Color(0xFF007B70),
          Color(0xFF00534F),
          Color(0xFF00796C),
          Color(0xFF004E48),
        ],
        stops: [0, .44, .78, 1],
      ),
      boxShadow: [
        BoxShadow(
          color: green.withValues(alpha: .22),
          blurRadius: 17,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(32),
        onTap: _busy ? null : _login,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13),
          child: Row(
            children: [
              const SizedBox(width: 35),
              Expanded(
                child: Center(
                  child: _busy
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Login',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
              ),
              const CircleAvatar(
                radius: 18,
                backgroundColor: Color(0xFF139D8A),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFE9FAF5),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const Positioned.fill(
          child: IgnorePointer(child: CustomPaint(painter: _LoginBackdrop())),
        ),
        SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final h = constraints.maxHeight;
              // Keep the same proportions on tall phones; allow scrolling on small screens/keyboard.
              final gap = (h / 760).clamp(.72, 1.16).toDouble();
              return SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.symmetric(horizontal: 34),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(height: 91 * gap),
                        Center(
                          child: Image.asset(
                            'assets/images/carelink_logo.png',
                            width: 225,
                            height: 55,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Text(
                              'CareLink',
                              style: TextStyle(
                                color: _deep,
                                fontSize: 42,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'YOUR HEALTH. OUR PRIORITY.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: navy,
                            letterSpacing: 2.4,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 43 * gap),
                        const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Welcome!',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 51,
                              height: 1.05,
                              color: Color(0xFF003F3B),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Log in to your CareLink account\nto continue your journey.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Color(0xFF546477),
                            fontSize: 16,
                            height: 1.35,
                          ),
                        ),
                        SizedBox(height: 17 * gap),
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(width: 50, child: Divider(color: green)),
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 10),
                              child: Icon(
                                Icons.favorite_border,
                                color: green,
                                size: 22,
                              ),
                            ),
                            SizedBox(width: 50, child: Divider(color: green)),
                          ],
                        ),
                        SizedBox(height: 18 * gap),
                        Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _softField(
                                TextFormField(
                                  controller: _username,
                                  enabled: !_busy,
                                  validator: _required,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [AutofillHints.username],
                                  decoration: _loginDecoration(
                                    'Username',
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 13),
                              _softField(
                                TextFormField(
                                  controller: _pass,
                                  enabled: !_busy,
                                  validator: _required,
                                  obscureText: _hide,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  autofillHints: const [AutofillHints.password],
                                  onFieldSubmitted: (_) => _login(),
                                  decoration: _loginDecoration(
                                    'Password',
                                    Icons.lock_outline_rounded,
                                    suffix: IconButton(
                                      tooltip: _hide
                                          ? 'Show password'
                                          : 'Hide password',
                                      onPressed: () =>
                                          setState(() => _hide = !_hide),
                                      icon: Icon(
                                        _hide
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                        color: navy,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : () => _open(
                                          context,
                                          const RecoveryPage(),
                                        ),
                                  child: const Text(
                                    'Forgot Password?',
                                    style: TextStyle(
                                      color: green,
                                      decoration: TextDecoration.underline,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                              _error(_message),
                              _loginButton(),
                            ],
                          ),
                        ),
                        SizedBox(height: 12 * gap),
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            const Text(
                              'Don’t have an account?',
                              style: TextStyle(
                                color: Color(0xFF546477),
                                fontSize: 13,
                              ),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _open(
                                      context,
                                      const RegistrationDetailsPage(),
                                    ),
                              child: const Text(
                                'Create an account',
                                style: TextStyle(
                                  color: green,
                                  fontSize: 13,
                                  decoration: TextDecoration.underline,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 70 * gap),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

/// Decorative artwork only. Controls and text remain native Flutter widgets.
class _LoginBackdrop extends CustomPainter {
  const _LoginBackdrop();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final bounds = Offset.zero & size;
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFDBF4EC),
            Color(0xFFF1FCF8),
            Color(0xFFD6F3E9),
            Color(0xFFB6E5D9),
          ],
          stops: [0, .40, .72, 1],
        ).createShader(bounds),
    );
    void glow(Offset center, double radius, Color color) {
      final rect = Rect.fromCircle(center: center, radius: radius);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
              .createShader(rect),
      );
    }

    glow(Offset(w * .42, h * .17), w * .65, const Color(0xDDFFFFFF));
    glow(Offset(w * .05, h * .9), w * .40, const Color(0xDDFFF2C7));
    glow(Offset(w * .9, h * .76), w * .45, const Color(0xAAC4EDE1));
    final wave = Path()
      ..moveTo(0, h * .79)
      ..cubicTo(w * .15, h * .92, w * .53, h * .83, w * .65, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      wave,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE2F7EF), Color(0xFF84CDBB)],
        ).createShader(bounds),
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .79)
        ..cubicTo(w * .15, h * .92, w * .53, h * .83, w * .65, h),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xCFFFFFFF),
    );
    final gold = Paint()
      ..color = const Color(0xAAAE9870)
      ..strokeWidth = .9
      ..style = PaintingStyle.stroke;
    canvas.drawPath(
      Path()
        ..moveTo(w * .65, 0)
        ..cubicTo(w * .74, h * .09, w * .94, h * .04, w, h * .20),
      gold,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h * .78)
        ..cubicTo(w * .16, h * .82, w * .17, h * .93, w * .57, h),
      gold,
    );
    void branch(
      Offset origin,
      double rotation,
      double scale,
      double opacity,
      double blur,
    ) {
      canvas.save();
      canvas.translate(origin.dx, origin.dy);
      canvas.rotate(rotation);
      canvas.scale(scale);
      final stem = Paint()
        ..color = const Color(0xFF507A65).withValues(alpha: opacity * .7)
        ..strokeWidth = 1.3
        ..style = PaintingStyle.stroke;
      if (blur > 0) stem.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(-11, -84, 8, -164),
        stem,
      );
      for (var i = 0; i < 6; i++) {
        final y = -14.0 - i * 24,
            side = i.isEven ? 1.0 : -1.0,
            length = 51.0 - i * 3;
        final tip = Offset(side * length, y - 38);
        final leaf = Path()
          ..moveTo(0, y)
          ..quadraticBezierTo(side * (length * .8), y + 1, tip.dx, tip.dy)
          ..quadraticBezierTo(side * 6, y - 42, 0, y)
          ..close();
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [
              const Color(0xFF125E49).withValues(alpha: opacity),
              const Color(0xFF83B69A).withValues(alpha: opacity * .8),
            ],
          ).createShader(Rect.fromLTRB(-65, y - 50, 65, y + 8));
        if (blur > 0) {
          paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
        }
        canvas.drawPath(leaf, paint);
        if (blur == 0) {
          canvas.drawLine(
            Offset(0, y),
            tip,
            Paint()
              ..color = const Color(0xFFB8D7B5).withValues(alpha: opacity * .6)
              ..strokeWidth = .7,
          );
        }
      }
      canvas.restore();
    }

    branch(Offset(w * .08, h * .2), .30, 1.3, .26, 8);
    branch(Offset(w * .97, h * .38), -.7, 1.35, .25, 7);
    branch(Offset(w * .78, h * 1.03), -.4, 1.3, .22, 9);
    branch(Offset(-w * .015, h * .29), -.45, 1.3, .65, 0);
    branch(Offset(w * .93, h * 1.01), -.35, 1.35, .82, 0);
    branch(Offset(w * .96, h * .98), .65, 1.15, .63, 0);
    for (final p in [
      Offset(w * .08, h * .12),
      Offset(w * .86, h * .89),
      Offset(w * .94, h * .92),
    ]) {
      glow(p, 7, const Color(0xBFFFF0BC));
      canvas.drawCircle(p, 1.5, Paint()..color = const Color(0xFFD4BA6B));
    }
  }

  @override
  bool shouldRepaint(covariant _LoginBackdrop oldDelegate) => false;
}
