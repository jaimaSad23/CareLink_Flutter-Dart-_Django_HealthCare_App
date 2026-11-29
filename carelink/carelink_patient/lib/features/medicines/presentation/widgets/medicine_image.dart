// medicine_image.dart
// Shows the medicine picture.
// If the database has no image link (or the link is broken), it shows a green box with a medicine icon.
// Used on BOTH pages (shopping card and details page).

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class MedicineImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit; // contain = whole picture is visible (cards), cover = fills the box (details page)

  const MedicineImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
  });

  // The green box with an icon
  Widget buildPlaceholder() {
    return const Center(child: Icon(Icons.medication, size: 48, color: green));
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: Colors.white,
        child: imageUrl.isEmpty
            ? buildPlaceholder()
            : Image.network(
                imageUrl,
                width: double.infinity,
                height: double.infinity,
                fit: fit,
                // if the picture cannot load, show the placeholder instead of crashing
                errorBuilder: (context, error, stackTrace) =>
                    buildPlaceholder(),
              ),
      ),
    );
  }
}
