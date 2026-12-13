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
      (Icons.home_outlined, Icons.home_rounded, 'Home', '/'),
      (
        Icons.medication_outlined,
        Icons.medication_rounded,
        'Medicines',
        '/medicines',
      ),
      (
        Icons.person_search_outlined,
        Icons.person_search_rounded,
        'Doctors',
        '/doctors',
      ),
      (Icons.science_outlined, Icons.science_rounded, 'Labs', '/labs'),
      (
        Icons.auto_awesome_outlined,
        Icons.auto_awesome_rounded,
        'AI Assistant',
        '/ai-assistant',
      ),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0A5C49).withValues(alpha: .16),
              blurRadius: 26,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: Material(
              color: const Color(0xE5EAF9F1),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
                side: const BorderSide(color: Color(0xEFFFFFFF)),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                child: Row(
                  children: [
                    for (final item in items)
                      Expanded(
                        child: _NavItem(
                          icon: item.$1,
                          selectedIcon: item.$2,
                          label: item.$3,
                          selected: selectedTab == item.$3,
                          semanticLabel: item.$3,
                          onTap: () {
                            if (item.$3 != selectedTab) {
                              Navigator.of(context)
                                  .pushReplacementNamed(item.$4);
                            }
                          },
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon, selectedIcon;
  final String label, semanticLabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: selected,
    button: true,
    label: semanticLabel,
    child: InkWell(
      borderRadius: BorderRadius.circular(20),
      splashColor: mintPressed.withValues(alpha: .22),
      highlightColor: mintPressed.withValues(alpha: .12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutCubic,
              padding: EdgeInsets.symmetric(
                horizontal: selected ? 14 : 8,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                gradient: selected
                    ? const LinearGradient(
                        colors: [Color(0xFF0D9367), Color(0xFF006D50)],
                      )
                    : null,
                borderRadius: BorderRadius.circular(16),
                boxShadow: selected
                    ? [
                        BoxShadow(
                          color: green.withValues(alpha: .35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : null,
              ),
              child: Icon(
                selected ? selectedIcon : icon,
                size: 22,
                color: selected ? Colors.white : navy.withValues(alpha: .75),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: TextStyle(
                fontSize: 11,
                color: selected ? deepMint : navy.withValues(alpha: .7),
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              ),
              child: SizedBox(
                height: 25,
                child: Center(
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: selected ? 30 : 0,
              height: 3,
              decoration: BoxDecoration(color: green, borderRadius: BorderRadius.circular(4)),
            ),
          ],
        ),
      ),
    ),
  );
}
