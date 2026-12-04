import 'package:flutter/material.dart';

import 'core/network/auth_session.dart';
import 'core/network/medication_api_client.dart';
import 'core/widgets/notification_icon.dart';
import 'features/cart/data/lab_cart_service.dart';
import 'features/cart/data/medicine_cart_service.dart';
import 'features/my_medication/data/reminder_service.dart';
import 'features/authentication.dart';

import 'features/labs/presentation/pages/lab_tests_page.dart';
import 'features/home/presentation/pages/patient_home_page.dart';
import 'features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'features/doctors/presentation/pages/find_doctor_page.dart';
import 'features/medicines/presentation/pages/medicine_shopping_page.dart';

import 'core/theme/medication_feature_theme.dart';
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
  bool _checking = AuthSession.token != null;
  String? _startupError;
  int _generation = AuthSession.generation;
  @override
  void initState() {
    super.initState();
    AuthSession.changes.addListener(_sessionChanged);
    if (_checking)
      _validateSession();
    else
      ReminderService.clearAccountReminders();
  }

  @override
  void dispose() {
    AuthSession.changes.removeListener(_sessionChanged);
    super.dispose();
  }

  void _sessionChanged() {
    if (!mounted) return;
    if (_generation != AuthSession.generation) {
      _generation = AuthSession.generation;
      MedicineCartService.resetBadge();
      LabCartService.resetBadge();
      NotificationIcon.resetBadge();
      if (AuthSession.role != 'patient')
        ReminderService.clearAccountReminders();
    }
    setState(() {
      _checking = false;
      _startupError = null;
    });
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
    if (_checking)
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_startupError != null)
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Could not verify your CareLink session.'),
                  Text(_startupError!),
                  FilledButton(
                    onPressed: _validateSession,
                    child: const Text('Retry'),
                  ),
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
  @override
  Widget build(BuildContext context) => MaterialApp(
    key: ValueKey(AuthSession.changes.value),
    title: 'CareLink',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: const Color(0xFFF0FFF9),
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087D62)),
      fontFamily: 'Roboto',
    ),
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
          scaffoldBackgroundColor: pageBackground,
          appBarTheme: base.appBarTheme.copyWith(
            backgroundColor: glassMint,
            foregroundColor: navy,
            elevation: 0,
            scrolledUnderElevation: 0,
          ),
          cardTheme: base.cardTheme.copyWith(
            color: glassMint,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: const BorderSide(color: cardBorder),
            ),
          ),
          splashColor: mintPressed.withValues(alpha: .30),
          highlightColor: mintPressed.withValues(alpha: .22),
          hoverColor: mintPressed.withValues(alpha: .18),
          inputDecorationTheme: base.inputDecorationTheme.copyWith(
            filled: true,
            fillColor: glassMint,
          ),
        ),
        child: child!,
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
