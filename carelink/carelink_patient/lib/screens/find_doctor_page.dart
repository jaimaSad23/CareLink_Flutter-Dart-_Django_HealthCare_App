import 'package:flutter/material.dart';

import '../models/doctor.dart';
import '../services/doctor_api_service.dart';

class FindDoctorPage extends StatefulWidget {
  const FindDoctorPage({super.key});

  @override
  State<FindDoctorPage> createState() => _FindDoctorPageState();
}

class _FindDoctorPageState extends State<FindDoctorPage> {
  static const Color navy = Color(0xFF101B43);
  static const Color green = Color(0xFF087D62);
  static const Color mint = Color(0xFFE5FAF2);
  static const Color muted = Color(0xFF77819A);

  final TextEditingController searchController = TextEditingController();

  late Future<List<Doctor>> doctorsFuture;

  String selectedSpecialty = 'All Specialties';
  String sortBy = 'Default';
  String searchText = '';

  final List<String> specialties = [
    'All Specialties',
    'Internal Medicine',
    'Endocrinology',
    'Cardiology',
    'Pediatrics',
    'Obstetrics & Gynecology',
  ];

  final List<IconData> specialtyIcons = [
    Icons.grid_view_rounded,
    Icons.medical_services_outlined,
    Icons.monitor_heart_outlined,
    Icons.favorite_border_rounded,
    Icons.child_care_outlined,
    Icons.female_rounded,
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
    setState(() {
      doctorsFuture = DoctorApiService.getDoctors();
    });
  }

  List<Doctor> filterDoctors(List<Doctor> doctors) {
    final query = searchText.trim().toLowerCase();

    final filtered = doctors.where((doctor) {
      final matchesSpecialty =
          selectedSpecialty == 'All Specialties' ||
          doctor.specialty.toLowerCase() == selectedSpecialty.toLowerCase();

      final matchesSearch =
          doctor.fullName.toLowerCase().contains(query) ||
          doctor.specialty.toLowerCase().contains(query) ||
          doctor.hospital.toLowerCase().contains(query);

      return matchesSpecialty && matchesSearch;
    }).toList();

    if (sortBy == 'Fee: Low to High') {
      filtered.sort((a, b) => a.consultationFee.compareTo(b.consultationFee));
    } else if (sortBy == 'Fee: High to Low') {
      filtered.sort((a, b) => b.consultationFee.compareTo(a.consultationFee));
    } else if (sortBy == 'Experience') {
      filtered.sort((a, b) => b.experienceYears.compareTo(a.experienceYears));
    } else if (sortBy == 'Name') {
      filtered.sort((a, b) => a.fullName.compareTo(b.fullName));
    }

    return filtered;
  }

  void showComingSoon(String feature) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$feature will be connected next.'),
        backgroundColor: green,
        behavior: SnackBarBehavior.floating,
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
                              padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  buildHeader(),
                                  const SizedBox(height: 28),
                                  buildHero(),
                                  const SizedBox(height: 22),
                                  buildSearchBar(),
                                  const SizedBox(height: 18),
                                  buildSpecialties(),
                                  const SizedBox(height: 28),
                                  buildSectionHeading(),
                                  const SizedBox(height: 15),
                                ],
                              ),
                            ),
                          ),
                          buildDoctorList(),
                          const SliverToBoxAdapter(child: SizedBox(height: 24)),
                        ],
                      ),
                    ),
                  ),
                ),
                buildBottomNavigation(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget buildHeader() {
    return Row(
      children: [
        SizedBox(
          width: 45,
          height: 45,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: -0.65,
                child: const Icon(
                  Icons.favorite_border_rounded,
                  color: Color(0xFF02B993),
                  size: 37,
                ),
              ),
              Transform.translate(
                offset: const Offset(7, 7),
                child: Transform.rotate(
                  angle: 0.65,
                  child: const Icon(
                    Icons.favorite_border_rounded,
                    color: navy,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 5),
        const Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: 'Care',
                style: TextStyle(color: navy),
              ),
              TextSpan(
                text: 'Link',
                style: TextStyle(color: green),
              ),
            ],
          ),
          style: TextStyle(
            fontSize: 29,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.3,
          ),
        ),
        const Spacer(),
        headerAction(Icons.shopping_cart_outlined, 'Cart'),
        const SizedBox(width: 7),
        Stack(
          children: [
            headerAction(Icons.notifications_none_rounded, 'Notifications'),
            Positioned(
              top: 7,
              right: 9,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFF05D48),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(width: 5),
        InkWell(
          onTap: () => showComingSoon('Profile'),
          borderRadius: BorderRadius.circular(30),
          child: const CircleAvatar(
            radius: 19,
            backgroundColor: Color(0xFFDCF5EB),
            child: Icon(Icons.person_outline_rounded, color: green),
          ),
        ),
        const Icon(Icons.keyboard_arrow_down_rounded, color: navy, size: 22),
      ],
    );
  }

  Widget headerAction(IconData icon, String title) {
    return IconButton(
      tooltip: title,
      onPressed: () => showComingSoon(title),
      icon: Icon(icon, color: navy, size: 26),
    );
  }

  Widget buildHero() {
    return Stack(
      children: [
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            width: 140,
            height: 120,
            decoration: BoxDecoration(
              color: const Color(0xFFDDF7EB),
              borderRadius: BorderRadius.circular(70),
            ),
            child: Icon(
              Icons.medical_services_outlined,
              size: 74,
              color: green.withValues(alpha: 0.25),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Find a Doctor',
                style: TextStyle(
                  color: navy,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 5),
              const SizedBox(
                width: 270,
                child: Text(
                  'Consult experienced and trusted doctors, online or in person.',
                  style: TextStyle(fontSize: 14.5, color: muted, height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget buildSearchBar() {
    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: green.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 17),
          const Icon(Icons.search_rounded, color: navy, size: 29),
          const SizedBox(width: 12),
          Expanded(
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() => searchText = value);
              },
              style: const TextStyle(color: navy, fontSize: 14),
              decoration: const InputDecoration(
                hintText: 'Search doctors, specialties or hospitals...',
                hintStyle: TextStyle(color: muted, fontSize: 13),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          Container(width: 1, height: 28, color: const Color(0xFFE5EBED)),
          IconButton(
            tooltip: 'Filter specialties',
            onPressed: showSpecialtyPicker,
            icon: const Icon(Icons.tune_rounded, color: green, size: 26),
          ),
          const SizedBox(width: 6),
        ],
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
                  setState(() {
                    selectedSpecialty = specialty;
                  });
                  Navigator.pop(sheetContext);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget buildSpecialties() {
    return SizedBox(
      height: 123,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: specialties.length,
        separatorBuilder: (_, _) => const SizedBox(width: 9),
        itemBuilder: (context, index) {
          final specialty = specialties[index];
          final selected = selectedSpecialty == specialty;

          return InkWell(
            onTap: () {
              setState(() {
                selectedSpecialty = specialty;
              });
            },
            borderRadius: BorderRadius.circular(15),
            child: Container(
              width: 116,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFFE3FAF2)
                    : Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: selected ? const Color(0xFFB9EEDD) : Colors.white,
                ),
                boxShadow: [
                  BoxShadow(
                    color: navy.withValues(alpha: 0.035),
                    blurRadius: 9,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 53,
                    height: 53,
                    decoration: const BoxDecoration(
                      color: mint,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(specialtyIcons[index], color: green, size: 27),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    specialty,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: navy,
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget buildSectionHeading() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Available Doctors',
            style: TextStyle(
              color: navy,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const Text('Sort By', style: TextStyle(color: muted, fontSize: 12)),
        const SizedBox(width: 7),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: sortBy,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, color: green),
              style: const TextStyle(color: muted, fontSize: 12),
              items:
                  [
                    'Default',
                    'Name',
                    'Fee: Low to High',
                    'Fee: High to Low',
                    'Experience',
                  ].map((value) {
                    return DropdownMenuItem(value: value, child: Text(value));
                  }).toList(),
              onChanged: (value) {
                if (value != null) {
                  setState(() => sortBy = value);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget buildDoctorList() {
    return FutureBuilder<List<Doctor>>(
      future: doctorsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(child: CircularProgressIndicator(color: green)),
          );
        }

        if (snapshot.hasError) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Icon(Icons.wifi_off_rounded, color: muted, size: 40),
                  const SizedBox(height: 12),
                  const Text(
                    'Unable to load doctors',
                    style: TextStyle(color: navy, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${snapshot.error}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  TextButton(
                    onPressed: refreshDoctors,
                    child: const Text('Try Again'),
                  ),
                ],
              ),
            ),
          );
        }

        final doctors = filterDoctors(snapshot.data ?? []);

        if (doctors.isEmpty) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(35),
              child: Center(
                child: Text(
                  'No doctors found for your search.',
                  style: TextStyle(color: muted),
                ),
              ),
            ),
          );
        }

        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          sliver: SliverList.builder(
            itemCount: doctors.length,
            itemBuilder: (context, index) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: buildDoctorCard(doctors[index]),
              );
            },
          ),
        );
      },
    );
  }

  Widget buildDoctorCard(Doctor doctor) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 590;

        return Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            boxShadow: [
              BoxShadow(
                color: navy.withValues(alpha: 0.045),
                blurRadius: 13,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: compact
              ? buildCompactDoctorCard(doctor)
              : buildWideDoctorCard(doctor),
        );
      },
    );
  }

  Widget buildDoctorAvatar(Doctor doctor, double size) {
    final photo = doctor.photoUrl;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFFE8F6F1),
        child: photo != null && photo.isNotEmpty
            ? Image.network(
                photo,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => buildPlaceholderAvatar(),
              )
            : buildPlaceholderAvatar(),
      ),
    );
  }

  Widget buildPlaceholderAvatar() {
    return const Icon(Icons.person_rounded, color: Color(0xFF7DBBAA), size: 54);
  }

  Widget buildDoctorInfo(Doctor doctor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          doctor.fullName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: navy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          doctor.specialty,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
        const SizedBox(height: 8),
        infoLine(Icons.workspace_premium_outlined, doctor.qualifications),
        const SizedBox(height: 4),
        infoLine(Icons.apartment_outlined, doctor.hospital),
      ],
    );
  }

  Widget infoLine(IconData icon, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: muted),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 11.5, height: 1.3),
          ),
        ),
      ],
    );
  }

  Widget buildConsultationInfo(Doctor doctor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(15),
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 4, backgroundColor: Color(0xFF13BA91)),
              SizedBox(width: 6),
              Text(
                'View Available Slots',
                style: TextStyle(color: green, fontSize: 10.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 11),
        const Row(
          children: [
            Icon(Icons.videocam_outlined, size: 17, color: muted),
            SizedBox(width: 6),
            Text(
              'Online Consultation',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 5),
        const Row(
          children: [
            Icon(Icons.location_on_outlined, size: 17, color: muted),
            SizedBox(width: 6),
            Text(
              'In-clinic Consultation',
              style: TextStyle(fontSize: 11, color: muted),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          '৳ ${doctor.consultationFee.toStringAsFixed(0)}',
          style: const TextStyle(
            color: green,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget bookingButton(Doctor doctor) {
    return SizedBox(
      height: 40,
      child: ElevatedButton(
        onPressed: () {
          showComingSoon('Doctor profile for ${doctor.fullName}');
        },
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Book Appointment',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
            ),
            SizedBox(width: 7),
            Icon(Icons.arrow_forward_rounded, size: 16),
          ],
        ),
      ),
    );
  }

  Widget buildWideDoctorCard(Doctor doctor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        buildDoctorAvatar(doctor, 122),
        const SizedBox(width: 17),
        Expanded(flex: 5, child: buildDoctorInfo(doctor)),
        const SizedBox(width: 12),
        Container(width: 1, height: 112, color: const Color(0xFFE9ECEF)),
        const SizedBox(width: 17),
        Expanded(
          flex: 4,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: buildConsultationInfo(doctor),
              ),
              const SizedBox(height: 8),
              bookingButton(doctor),
            ],
          ),
        ),
      ],
    );
  }

  Widget buildCompactDoctorCard(Doctor doctor) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            buildDoctorAvatar(doctor, 94),
            const SizedBox(width: 12),
            Expanded(child: buildDoctorInfo(doctor)),
            const Icon(Icons.favorite_border_rounded, color: muted, size: 21),
          ],
        ),
        const SizedBox(height: 13),
        const Divider(color: Color(0xFFF0F2F4), height: 1),
        const SizedBox(height: 11),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(child: buildConsultationInfo(doctor)),
            const SizedBox(width: 6),
            bookingButton(doctor),
          ],
        ),
      ],
    );
  }

  Widget buildBottomNavigation() {
    final items = [
      (Icons.home_rounded, 'Home'),
      (Icons.medication_outlined, 'Medicines'),
      (Icons.person_search_outlined, 'Doctors'),
      (Icons.science_outlined, 'Labs'),
      (Icons.smart_toy_outlined, 'AI Assistant'),
    ];

    return Container(
      padding: const EdgeInsets.only(top: 10, bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: navy.withValues(alpha: 0.07),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: Row(
            children: [
              for (final item in items)
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (item.$2 != 'Doctors') {
                        showComingSoon(item.$2);
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.$1,
                          size: 27,
                          color: item.$2 == 'Doctors'
                              ? green
                              : const Color(0xFF8189A5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.$2,
                          style: TextStyle(
                            fontSize: 11,
                            color: item.$2 == 'Doctors'
                                ? green
                                : const Color(0xFF8189A5),
                            fontWeight: item.$2 == 'Doctors'
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 48,
                          height: 3,
                          decoration: BoxDecoration(
                            color: item.$2 == 'Doctors'
                                ? green
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
