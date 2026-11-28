import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';

/// Temporary navigation from the uploaded snapshot. Other tabs are placeholders.
class DoctorBottomNavigation extends StatelessWidget {
  const DoctorBottomNavigation({super.key, required this.onUnavailableFeature});
  final ValueChanged<String> onUnavailableFeature;

  @override
  Widget build(BuildContext context) {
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
                        onUnavailableFeature(item.$2);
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
