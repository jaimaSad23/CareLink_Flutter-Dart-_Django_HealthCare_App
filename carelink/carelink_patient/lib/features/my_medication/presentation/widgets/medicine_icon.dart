// ==================================================
// WIDGET: MedicineIcon & MedicineCategoryChip
// PURPOSE: Displays visually distinct medicine identification components:
//          - MedicineIcon: SHAPE indicates dosage form (tablet, capsule, syrup, etc.)
//                          COLOUR indicates therapeutic category.
//          - MedicineCategoryChip: Small label badge with category name.
// NOTE: Category is a visual recognition hint based on the active ingredient (generic name);
//       it is NOT medical advice or clinical diagnosis.
// ==================================================

import 'package:flutter/material.dart';

import '../../domain/medicine_category.dart';

class MedicineIcon extends StatelessWidget {
  final String form;
  final MedicineCategory category;
  final double size;
  final bool showTooltip;

  const MedicineIcon({
    super.key,
    required this.form,
    required this.category,
    this.size = 46,
    this.showTooltip = true,
  });

  @override
  Widget build(BuildContext context) {
    final shapeWidget = _buildShape(context);

    final iconContent = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: category.colour.withValues(alpha: 0.15),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: shapeWidget,
    );

    if (!showTooltip) {
      return iconContent;
    }

    return Tooltip(
      message:
          '${category.label} • Recognition hint based on active ingredient, not medical advice.',
      child: iconContent,
    );
  }

  // SECTION 1: Shape Dispatch by Dosage Form
  Widget _buildShape(BuildContext context) {
    final f = form.trim().toLowerCase();

    if (f.contains('tab')) {
      return _buildTablet();
    } else if (f.contains('cap')) {
      return _buildCapsule();
    } else if (f.contains('syrup') ||
        f.contains('suspension') ||
        f.contains('liquid') ||
        f.contains('solution') ||
        f.contains('elixir')) {
      return Icon(
        Icons.medication_liquid,
        color: category.colour,
        size: size * 0.54,
      );
    } else if (f.contains('inj') ||
        f.contains('vaccine') ||
        f.contains('infusion')) {
      return Icon(Icons.vaccines, color: category.colour, size: size * 0.54);
    } else if (f.contains('drop')) {
      return Icon(Icons.water_drop, color: category.colour, size: size * 0.54);
    } else {
      // cream, inhaler, spray, lotion, or other forms
      return Icon(Icons.medication, color: category.colour, size: size * 0.54);
    }
  }

  // SECTION 2: Tablet Pill (Round with Score Line, drawn with Containers)
  Widget _buildTablet() {
    final pillDiameter = size * 0.52;
    return Container(
      width: pillDiameter,
      height: pillDiameter,
      decoration: BoxDecoration(
        color: category.colour,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: category.colour.withValues(alpha: 0.35),
            blurRadius: 3,
            offset: const Offset(0, 1.5),
          ),
        ],
      ),
      child: Center(
        child: Transform.rotate(
          angle: -0.785398, // -45 degree score line across the tablet
          child: Container(
            width: 1.8,
            height: pillDiameter * 0.78,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ),
    );
  }

  // SECTION 3: Capsule Pill (Two-Half Rounded Capsule, drawn with Containers)
  Widget _buildCapsule() {
    final capsuleWidth = size * 0.28;
    final capsuleHeight = size * 0.56;
    final halfHeight = capsuleHeight / 2;

    return Transform.rotate(
      angle: -0.785398, // -45 degree angle for natural pill tilt
      child: Container(
        width: capsuleWidth,
        height: capsuleHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(capsuleWidth / 2),
          boxShadow: [
            BoxShadow(
              color: category.colour.withValues(alpha: 0.3),
              blurRadius: 3,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Top half: Category colour
            Container(
              width: capsuleWidth,
              height: halfHeight,
              decoration: BoxDecoration(
                color: category.colour,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(capsuleWidth / 2),
                ),
              ),
            ),
            // Bottom half: White/neutral with subtle border
            Container(
              width: capsuleWidth,
              height: halfHeight,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  left: BorderSide(
                    color: category.colour.withValues(alpha: 0.5),
                    width: 1,
                  ),
                  right: BorderSide(
                    color: category.colour.withValues(alpha: 0.5),
                    width: 1,
                  ),
                  bottom: BorderSide(
                    color: category.colour.withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(capsuleWidth / 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// SECTION 4: Small Category Chip Widget
/// Small badge showing the category label in its theme color.
/// NOTE: Tooltip and comment remind that this is a visual recognition hint, not medical advice.
class MedicineCategoryChip extends StatelessWidget {
  final MedicineCategory category;

  const MedicineCategoryChip({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message:
          '${category.label} • Recognition hint based on active ingredient, not medical advice.',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: category.colour.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          category.label,
          style: TextStyle(
            color: category.colour,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
