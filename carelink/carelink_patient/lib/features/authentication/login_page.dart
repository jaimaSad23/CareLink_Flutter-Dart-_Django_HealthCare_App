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
      }, timeout: const Duration(seconds: 60)) as Map<String, dynamic>;
      if (!mounted) return;
      TextInput.finishAutofillContext();
      // The role comes from Django, not a client-selected account type.
      await AuthSession.begin(data);
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.message);
    } on StateError catch (e) {
      if (mounted) setState(() => _message = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _message = 'Login failed. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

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
          child: Center(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/images/carelink_logo.png',
                        width: 220,
                        height: 56,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Text(
                          'CareLink',
                          style: TextStyle(
                            color: _deep,
                            fontSize: 40,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'YOUR HEALTH. OUR PRIORITY.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11,
                        color: navy,
                        letterSpacing: 2.6,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 28),
                    GlassCard(
                      radius: 28,
                      padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
                      child: AutofillGroup(
                        child: Form(
                          key: _form,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'Welcome back',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 34,
                                  height: 1.05,
                                  color: Color(0xFF003F3B),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Log in to continue your health journey.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(0xFF546477),
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 24),
                              TextFormField(
                                controller: _username,
                                enabled: !_busy,
                                validator: _required,
                                textInputAction: TextInputAction.next,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                autofillHints: const [
                                  AutofillHints.username,
                                  AutofillHints.email,
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Username or email',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _pass,
                                enabled: !_busy,
                                validator: _required,
                                obscureText: _hide,
                                autocorrect: false,
                                enableSuggestions: false,
                                textInputAction: TextInputAction.done,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) => _login(),
                                decoration: InputDecoration(
                                  labelText: 'Password',
                                  prefixIcon: const Icon(
                                    Icons.lock_outline_rounded,
                                  ),
                                  suffixIcon: IconButton(
                                    tooltip: _hide
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: () =>
                                        setState(() => _hide = !_hide),
                                    icon: Icon(
                                      _hide
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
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
                                  child: const Text('Forgot password?'),
                                ),
                              ),
                              AnimatedSwitcher(
                                duration: const Duration(milliseconds: 200),
                                child: _message == null
                                    ? const SizedBox.shrink()
                                    : _ErrorBanner(message: _message!),
                              ),
                              const SizedBox(height: 6),
                              GradientButton(
                                label: 'Log in',
                                busy: _busy,
                                trailingArrow: true,
                                onPressed: _login,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'New to CareLink?',
                          style: TextStyle(
                            color: Color(0xFF546477),
                            fontSize: 14,
                          ),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _open(
                                  context,
                                  const RegistrationDetailsPage(),
                                ),
                          child: const Text('Create an account'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 15,
                          color: muted,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Encrypted session • Your data stays private',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: danger.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: danger.withValues(alpha: .25)),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.error_outline_rounded, color: danger, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(
              color: Color(0xFFB3261E),
              fontSize: 13,
              height: 1.35,
            ),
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
