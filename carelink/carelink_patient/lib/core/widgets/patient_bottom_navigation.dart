import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';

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
      padding: const EdgeInsets.fromLTRB(12, 5, 12, 8),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(23),
          boxShadow: [
            BoxShadow(
              color: deepMint.withValues(alpha: .12),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
            child: Material(
              color: glassMint.withValues(alpha: .92),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(23),
                side: const BorderSide(color: Color(0xEFFFFFFF)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                child: Row(
                  children: [
                    for (final item in items)
                      Expanded(
                        child: Semantics(
                          selected: selectedTab == item.$2,
                          button: true,
                          label: item.$2,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(17),
                            splashColor: mintPressed.withValues(alpha: .30),
                            highlightColor: mintPressed.withValues(alpha: .25),
                            hoverColor: mintPressed.withValues(alpha: .20),
                            onTap: () {
                              if (item.$2 != selectedTab)
                                Navigator.of(context)
                                    .pushReplacementNamed(item.$3);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 3),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selectedTab == item.$2
                                          ? const Color(0xFFB6E5D3)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(13),
                                    ),
                                    child: Icon(
                                      item.$1,
                                      size: 23,
                                      color: selectedTab == item.$2
                                          ? deepMint
                                          : navy,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    item.$2 == 'AI Assistant' ? 'AI' : item.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: selectedTab == item.$2
                                          ? deepMint
                                          : navy,
                                      fontWeight: selectedTab == item.$2
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
