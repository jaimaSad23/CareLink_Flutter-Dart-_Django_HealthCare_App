import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../data/doctor_api_service.dart';
import '../../domain/doctor.dart';
import '../widgets/doctor_bottom_navigation.dart';
import '../../../../core/widgets/patient_header.dart';
import '../widgets/doctor_directory_hero.dart';
import '../widgets/doctor_list_heading.dart';
import '../widgets/doctor_results_sliver.dart';
import '../widgets/doctor_search_bar.dart';
import '../widgets/specialty_carousel.dart';
import 'doctor_profile_page.dart';

/// Doctor directory screen: manages state, fetching, filtering choices and callbacks.
/// Visual sections live in presentation/widgets; API in data; entities in domain.
class FindDoctorPage extends StatefulWidget {
  const FindDoctorPage({super.key});

  @override
  State<FindDoctorPage> createState() => _FindDoctorPageState();
}

class _FindDoctorPageState extends State<FindDoctorPage> {
  final TextEditingController searchController = TextEditingController();
  late Future<List<Doctor>> doctorsFuture;

  String selectedSpecialty = 'All Specialties';
  String sortBy = 'Default';
  String searchText = '';

  // Preserved from the uploaded snapshot. Can later be generated from API data.
  final List<String> specialties = const [
    'All Specialties',
    'Internal Medicine',
    'Endocrinology',
    'Cardiology',
    'Pediatrics',
    'Obstetrics & Gynecology',
    'Neurology',
    'Orthopedics',
  ];

  final List<IconData> specialtyIcons = const [
    Icons.grid_view_rounded,
    Icons.medical_services_outlined,
    Icons.monitor_heart_outlined,
    Icons.favorite_border_rounded,
    Icons.child_care_outlined,
    Icons.female_rounded,
    Icons.psychology_outlined,
    Icons.accessibility_new_outlined,
  ];

  @override
  void initState() {
    super.initState();
    doctorsFuture = DoctorApiService.getDoctors();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  void refreshDoctors() {
    setState(() => doctorsFuture = DoctorApiService.getDoctors());
  }

  void openDoctorProfile(Doctor doctor) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorProfilePage(doctor: doctor),
      ),
    );
  }

  void showSpecialtyPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Choose a Specialty',
                style: TextStyle(
                  color: navy,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final specialty in specialties)
              ListTile(
                title: Text(specialty),
                trailing: selectedSpecialty == specialty
                    ? const Icon(Icons.check, color: green)
                    : null,
                onTap: () {
                  setState(() => selectedSpecialty = specialty);
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0FFF9),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned(
              top: 70,
              right: -100,
              child: CircleAvatar(
                radius: 180,
                backgroundColor: mint.withValues(alpha: 0.7),
              ),
            ),
            Positioned(
              top: 440,
              left: -130,
              child: CircleAvatar(
                radius: 200,
                backgroundColor: const Color(0xFFDFFBF3).withValues(alpha: 0.6),
              ),
            ),
            Column(
              children: [
                Expanded(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 980),
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const PatientHeader(),
                                  const SizedBox(height: 28),
                                  const DoctorDirectoryHero(),
                                  const SizedBox(height: 22),
                                  DoctorSearchBar(
                                    controller: searchController,
                                    onSearchChanged: (value) =>
                                        setState(() => searchText = value),
                                    onFilterPressed: showSpecialtyPicker,
                                  ),
                                  const SizedBox(height: 18),
                                  SpecialtyCarousel(
                                    specialties: specialties,
                                    specialtyIcons: specialtyIcons,
                                    selectedSpecialty: selectedSpecialty,
                                    onSelected: (value) => setState(
                                      () => selectedSpecialty = value,
                                    ),
                                  ),
                                  const SizedBox(height: 28),
                                  DoctorListHeading(
                                    sortBy: sortBy,
                                    onSortChanged: (value) {
                                      if (value != null)
                                        setState(() => sortBy = value);
                                    },
                                  ),
                                  const SizedBox(height: 15),
                                ],
                              ),
                            ),
                          ),
                          DoctorResultsSliver(
                            doctorsFuture: doctorsFuture,
                            searchText: searchText,
                            selectedSpecialty: selectedSpecialty,
                            sortBy: sortBy,
                            onRetry: refreshDoctors,
                            onBook: openDoctorProfile,
                          ),
                          const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ],
                      ),
                    ),
                  ),
                ),
                const DoctorBottomNavigation(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
