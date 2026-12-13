import '../../../medicines/presentation/widgets/medicine_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../../../core/widgets/patient_header.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../../data/patient_account_service.dart';
import '../../domain/patient_account.dart';
import '../../../ai_assistant/presentation/pages/ai_assistant_page.dart';
import '../widgets/home_patient_overview.dart';
import 'book_appointment_page.dart';
import '../widgets/home_quick_actions.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_health_tips.dart';
import '../../../doctors/data/doctor_api_service.dart';
import '../../../labs/data/lab_api_service.dart';
import '../../../medicines/data/medicine_api_service.dart';

class PatientHomePage extends StatefulWidget {
  const PatientHomePage({super.key});

  @override
  State<PatientHomePage> createState() => _PatientHomePageState();
}

class _PatientHomePageState extends State<PatientHomePage> {
  late Future<PatientAccount> _accountFuture;

  @override
  void initState() {
    super.initState();
    _accountFuture = PatientAccountService.fetchAccount();
    // Warm the shared cache after the first frame so Doctors, Medicines and
    // Labs open instantly. Failures are ignored; each page retries itself.
    WidgetsBinding.instance.addPostFrameCallback((_) => _prefetchTabs());
  }

  void _prefetchTabs() {
    for (final request in <Future<Object?> Function()>[
      DoctorApiService.getDoctors,
      () => MedicineApiService().getCategories(),
      LabApiService.catalogue,
    ]) {
      request().then<void>((_) {}, onError: (Object _) {});
    }
    // Medicine list + photos: photos are saved on the phone so the
    // medicine tab shows them instantly.
    MedicineApiService().getMedicines().then<void>(
      (items) => MedicineImage.warm(items.map((m) => m.imageUrl)),
      onError: (Object _) {},
    );
  }

  void _reloadAccount() {
    setState(() {
      _accountFuture = PatientAccountService.fetchAccount();
    });
  }

  void _openAI() {
    Navigator.of(context).pushReplacementNamed('/ai-assistant');
  }

  void _askAI(String message) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: '/ai-assistant'),
        builder: (_) => AIAssistantPage(initialMessage: message),
      ),
    );
  }

  Future<void> _bookAppointment() async {
    final route = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const BookAppointmentPage()),
    );
    if (!mounted || route == null) return;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: PostLoginBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        PatientHeader(onProfileUpdated: _reloadAccount),
                        const SizedBox(height: 12),
                        HomePatientOverview(
                          accountFuture: _accountFuture,
                          onRetry: _reloadAccount,
                        ),
                        const SizedBox(height: 12),
                        const HomeQuickActions(),
                        const SizedBox(height: 12),
                        HomeAppointmentSection(onBook: _bookAppointment),
                        const SizedBox(height: 12),
                        const HomeReminderSection(),
                        const SizedBox(height: 12),
                        HomeHealthTips(onOpenAI: _openAI, onAskTip: _askAI),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: PatientBottomNavigation(selectedTab: 'Home'),
      ),
    );
  }
}
