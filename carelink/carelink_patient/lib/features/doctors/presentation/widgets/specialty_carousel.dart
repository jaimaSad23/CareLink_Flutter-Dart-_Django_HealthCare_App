import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class SpecialtyCarousel extends StatelessWidget {
  const SpecialtyCarousel({
    super.key,
    required this.specialties,
    required this.specialtyIcons,
    required this.selectedSpecialty,
    required this.onSelected,
  });

  final List<String> specialties;
  final List<IconData> specialtyIcons;
  final String selectedSpecialty;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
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
            onTap: () => onSelected(specialty),
            borderRadius: BorderRadius.circular(23),
            child: Container(
              width: 116,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: selected ? const [Color(0xF2E7FFF3), Color(0xCCA6E6D0)] : const [Color(0xF2FFFFFF), Color(0xCCE1F5E9)]),
                borderRadius: BorderRadius.circular(23),
                border: Border.all(
                  color: selected ? green : Colors.white,
                  width: 1.5,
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
                      fontSize: 12.5,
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
}
