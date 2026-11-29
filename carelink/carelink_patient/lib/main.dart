import 'package:flutter/material.dart';

import 'features/home/presentation/pages/patient_home_page.dart';
import 'features/ai_assistant/presentation/pages/ai_assistant_page.dart';
import 'features/doctors/presentation/pages/find_doctor_page.dart';
import 'features/medicines/presentation/pages/medicine_shopping_page.dart';

void main() {
  runApp(const CareLinkApp());
}

class CareLinkApp extends StatelessWidget {
  const CareLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CareLink',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF0FFF9),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF087D62)),
        fontFamily: 'Roboto',
      ),
      home: const PatientHomePage(),
      routes: {
        '/doctors': (_) => const FindDoctorPage(),
        '/medicines': (_) => const MedicineShoppingPage(),
        '/ai-assistant': (_) => const AIAssistantPage(),
      },
    );
  }
}
