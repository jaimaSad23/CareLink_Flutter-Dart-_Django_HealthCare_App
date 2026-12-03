import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';

/// Shared patient navigation. Home, Doctors, Medicines and AI Assistant share this navigation.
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
    final items = [
      (Icons.home_rounded, 'Home'),
      (Icons.medication_outlined, 'Medicines'),
      (Icons.person_search_outlined, 'Doctors'),
      (Icons.science_outlined, 'Labs'),
      if (showProfile) (Icons.person_rounded, 'Profile') else (Icons.smart_toy_outlined, 'AI Assistant'),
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
                      if (item.$2 == selectedTab) return;
                      if (showProfile) {
                        final route = const {'Home': '/', 'Medicines': '/medicines', 'Doctors': '/doctors', 'Labs': '/labs'}[item.$2];
                        if (route != null) Navigator.of(context).pushNamedAndRemoveUntil(route, (_) => false);
                        return;
                      }
                      if (item.$2 == 'Home') {
                        Navigator.of(context).pushReplacementNamed('/');
                      } else if (item.$2 == 'Doctors') {
                        Navigator.of(context).pushReplacementNamed('/doctors');
                      } else if (item.$2 == 'Medicines') {
                        Navigator.of(context)
                            .pushReplacementNamed('/medicines');
                      } else if (item.$2 == 'Labs') {
                        Navigator.of(context).pushReplacementNamed('/labs');
                      } else if (item.$2 == 'AI Assistant') {
                        Navigator.of(context)
                            .pushReplacementNamed('/ai-assistant');
                      }
                    },
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.$1,
                          size: 27,
                          color: item.$2 == selectedTab
                              ? green
                              : const Color(0xFF8189A5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          item.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: item.$2 == selectedTab
                                ? green
                                : const Color(0xFF8189A5),
                            fontWeight: item.$2 == selectedTab
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Container(
                          width: 48,
                          height: 3,
                          decoration: BoxDecoration(
                            color: item.$2 == selectedTab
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
