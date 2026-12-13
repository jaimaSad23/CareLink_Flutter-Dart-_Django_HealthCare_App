import 'package:flutter/material.dart';

import 'core/network/auth_session.dart';
import 'core/network/medication_api_client.dart';
import 'core/widgets/notification_icon.dart';
import 'core/widgets/profile_switcher_sheet.dart';
import 'features/cart/data/lab_cart_service.dart';
import 'features/cart/data/medicine_cart_service.dart';
import 'features/my_medication/data/reminder_service.dart';
import 'features/my_medication/data/medicine_api_service.dart';
import 'features/authentication.dart';

import 'features/labs/presentation/pages/lab_tests_page.dart';
import 'features/home/presentation/pages/patient_home_page.dart';
import 'features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'features/doctors/presentation/pages/find_doctor_page.dart';
import 'features/medicines/presentation/pages/medicine_shopping_page.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/medication_feature_theme.dart';
import 'core/widgets/carelink_ui.dart';
import 'core/theme/carelink_colors.dart';
import 'features/my_medication/presentation/pages/my_medication_page.dart';
import 'features/upload_prescription/presentation/pages/upload_prescription_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AuthSession.restore();
  runApp(const CareLinkApp());
}

class CareLinkApp extends StatefulWidget {
  const CareLinkApp({super.key});
  @override
  State<CareLinkApp> createState() => _CareLinkAppState();
}

class _CareLinkAppState extends State<CareLinkApp> {
  // The saved session opens the app at once; it is verified in the background
  // (an expired session signs out automatically on the first 401).
  bool _checking = false;
  String? _startupError;
  int _generation = AuthSession.generation;
  bool _wasFamily = AuthSession.familyMode;
  @override
  void initState() {
    super.initState();
    AuthSession.changes.addListener(_sessionChanged);
    if (AuthSession.refreshRemindersOnRestore) { _refreshActiveReminders(); }
    if (AuthSession.token != null) {
      _validateInBackground();
    } else {
      ReminderService.clearAccountReminders();
    }
  }

  @override
  void dispose() {
    AuthSession.changes.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<void> _refreshActiveReminders() async {
    final epoch = AuthSession.generation;
    await ReminderService.clearAccountReminders();
    bool refreshed = AuthSession.role != 'patient';
    if (AuthSession.role == 'patient' && epoch == AuthSession.generation) {
      try {
        final rows = await MedicineApiService().fetchMedicines();
        if (epoch == AuthSession.generation) refreshed = await ReminderService.syncAll(rows);
      } catch (_) {
        // The medication page can refresh reminders when connectivity returns.
      }
    }
    if (refreshed && epoch == AuthSession.generation && !AuthSession.familyMode) await AuthSession.clearFamilyMarker();
  }

  void _sessionChanged() {
    if (!mounted) return;
    if (_generation != AuthSession.generation) {
      _generation = AuthSession.generation;
      MedicineCartService.resetBadge();
      LabCartService.resetBadge();
      NotificationIcon.resetBadge();
      if (AuthSession.role != 'patient') {
        ReminderService.clearAccountReminders();
      } else if (AuthSession.familyMode || _wasFamily) {
        _refreshActiveReminders();
      }
      _wasFamily = AuthSession.familyMode;
    }
    setState(() {
      _checking = false;
      _startupError = null;
    });
  }

  Future<void> _validateInBackground() async {
    final epoch = AuthSession.generation;
    try {
      final data =
          await ApiClient().get('/api/auth/me/') as Map<String, dynamic>;
      if (!mounted || epoch != AuthSession.generation) return;
      if (data['role'] != AuthSession.role) {
        await AuthSession.clear();
        return;
      }
      if (AuthSession.role != 'patient') {
        ReminderService.clearAccountReminders();
      }
    } catch (_) {
      // Offline or slow network: keep the app usable; pages show their own
      // retry messages and a 401 signs out through SessionHttp.
    }
  }

  Future<void> _validateSession() async {
    setState(() {
      _checking = true;
      _startupError = null;
    });
    final epoch = AuthSession.generation;
    try {
      final data =
          await ApiClient().get('/api/auth/me/') as Map<String, dynamic>;
      if (!mounted || epoch != AuthSession.generation) return;
      if (data['role'] != AuthSession.role) {
        await AuthSession.clear();
        return;
      }
      if (AuthSession.role != 'patient')
        ReminderService.clearAccountReminders();
      setState(() => _checking = false);
    } catch (error) {
      if (!mounted || epoch != AuthSession.generation) return;
      setState(() {
        _checking = false;
        _startupError = error.toString();
      });
    }
  }

  Widget _home() {
    if (_checking) return const _BrandedLoading();
    if (_startupError != null)
      return Scaffold(
        body: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFEAFBF5), Color(0xFFC9F4E7)],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: GlassCard(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const IconBadge(
                          icon: Icons.cloud_off_rounded,
                          size: 64,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Could not verify your session',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            color: navy,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _startupError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: muted, height: 1.4),
                        ),
                        const SizedBox(height: 20),
                        GradientButton(
                          label: 'Try again',
                          icon: Icons.refresh_rounded,
                          onPressed: _validateSession,
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () async {
                            try {
                              await AuthSession.clear();
                            } catch (_) {}
                          },
                          child: const Text('Return to login'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    if (AuthSession.token == null) return const CareLinkLoginPage();
    if (AuthSession.registration != null)
      return const RegistrationSuccessPage();
    return AuthSession.role == 'admin'
        ? const CareLinkAdminPage()
        : const PatientHomePage();
  }

  Widget _patient(Widget page) =>
      AuthSession.role == 'patient' &&
          AuthSession.token != null &&
          !_checking &&
          _startupError == null &&
          AuthSession.registration == null
      ? page
      : _home();
  // A fresh navigator key per session so switching profile starts a new page
  // stack (a reused GlobalKey would carry the old pages over).
  GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  int _navigatorKeyFor = AuthSession.changes.value;

  GlobalKey<NavigatorState> get _currentNavigatorKey {
    if (_navigatorKeyFor != AuthSession.changes.value) {
      _navigatorKeyFor = AuthSession.changes.value;
      _navigatorKey = GlobalKey<NavigatorState>();
    }
    return _navigatorKey;
  }

  void _openProfileSwitcher() {
    final context = _navigatorKey.currentContext;
    if (context != null) showProfileSwitcher(context);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    key: ValueKey(AuthSession.changes.value),
    navigatorKey: _currentNavigatorKey,
    title: 'CareLink',
    debugShowCheckedModeBanner: false,
    theme: buildCareLinkTheme(),
    // Keep sign-in and registration styling separate from authenticated pages.
    builder: (context, child) {
      final base = Theme.of(context);
      if (AuthSession.token == null ||
          AuthSession.registration != null ||
          _checking ||
          _startupError != null) {
        return child!;
      }
      return Theme(
        data: base.copyWith(
          // Transparent so the shared mint background shows on every page.
          scaffoldBackgroundColor: Colors.transparent,
          appBarTheme: base.appBarTheme.copyWith(
            backgroundColor: glassMint.withValues(alpha: .94),
            foregroundColor: navy,
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          splashColor: mintPressed.withValues(alpha: .22),
          highlightColor: mintPressed.withValues(alpha: .14),
          hoverColor: mintPressed.withValues(alpha: .12),
        ),
        child: AuthSession.familyMode
            ? Column(
                children: [
                  Material(
                    color: const Color(0xFF087D62),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: Row(children: [
                          const Icon(Icons.groups_outlined, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Expanded(child: Text('Profile mode: ${AuthSession.familyName}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                          TextButton.icon(
                            onPressed: _openProfileSwitcher,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                            label: const Text('Switch'),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child!)),
                ],
              )
            : child!,
      );
    },
    home: _home(),
    routes: {
      '/labs': (_) => _patient(const LabTestsPage()),
      '/doctors': (_) => _patient(const FindDoctorPage()),
      '/medicines': (_) => _patient(const MedicineShoppingPage()),
      '/ai-assistant': (_) => _patient(const AIAssistantPage()),
      '/my-medication': (_) =>
          _patient(const MedicationFeatureTheme(child: MyMedicationPage())),
      '/upload-prescription': (_) => _patient(
        const MedicationFeatureTheme(child: UploadPrescriptionPage()),
      ),
    },
  );
}

/// Shown while the stored session is verified at start-up.
class _BrandedLoading extends StatelessWidget {
  const _BrandedLoading();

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
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/carelink_logo.png',
              width: 200,
              height: 60,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const Text(
                'CareLink',
                style: TextStyle(
                  color: tealDeep,
                  fontSize: 36,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(height: 22),
            const SizedBox(
              width: 140,
              child: LinearProgressIndicator(minHeight: 4),
            ),
            const SizedBox(height: 12),
            const Text(
              'Securing your session…',
              style: TextStyle(color: muted, fontSize: 13),
            ),
          ],
        ),
      ),
    ),
  );
}
