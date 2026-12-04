import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';

/// Shared patient navigation. The last tab stays AI Assistant on every page.
class PatientBottomNavigation extends StatelessWidget {
  const PatientBottomNavigation({
    super.key,
    required this.selectedTab,
    this.showProfile = false,
  });

  final String selectedTab;
  final bool showProfile;

  @override
  Widget build(BuildContext context) {
    final items = const [
      (Icons.home_outlined, 'Home', '/'),
      (Icons.medication_outlined, 'Medicines', '/medicines'),
      (Icons.person_search_outlined, 'Doctors', '/doctors'),
      (Icons.science_outlined, 'Labs', '/labs'),
      (Icons.smart_toy_outlined, 'AI Assistant', '/ai-assistant'),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xD9F4FFF9),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: Colors.white.withValues(alpha: 0.85)),
              boxShadow: [
                BoxShadow(
                  color: green.withValues(alpha: 0.10),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Row(
              children: [
                for (final item in items)
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () {
                        if (item.$2 == selectedTab) return;
                        Navigator.of(context).pushReplacementNamed(item.$3);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: item.$2 == selectedTab ? mint : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(
                                item.$1,
                                size: 26,
                                color: item.$2 == selectedTab ? green : const Color(0xFF3F455C),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.$2 == 'AI Assistant' ? 'AI' : item.$2,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: item.$2 == selectedTab ? green : const Color(0xFF3F455C),
                                fontWeight: item.$2 == selectedTab ? FontWeight.w700 : FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 3),
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: 42,
                              height: 3.4,
                              decoration: BoxDecoration(
                                color: item.$2 == selectedTab ? green : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
