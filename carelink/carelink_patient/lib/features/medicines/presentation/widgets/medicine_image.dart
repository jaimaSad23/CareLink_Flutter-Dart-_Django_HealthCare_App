import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class MedicineImage extends StatelessWidget {
  const MedicineImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.label,
    this.subtitle,
  });

  final String imageUrl;
  final BoxFit fit;
  final String? label;
  final String? subtitle;

  // Exact file names only: never substitute a different brand or strength.
  static const _bundledPhotos = <String>{
    'ace-500-mg.webp',
    'ambrox-syrup-100-ml.webp',
    'anxit-0-5-mg.webp',
    'atova-10-mg.jpeg',
    'augmentin-625-mg-tablet.webp',
    'becosule.jpeg',
    'betnovate-cream-15-g.webp',
    'brufen-400-mg.webp',
    'burnol-cream-20-g.jpeg',
    'calcium-vitamin-d3.webp',
    'candid-cream-15-g.jpg',
    'ceevit-250-mg.webp',
    'centrum.jpg',
    'cetirizine-10-mg.jpeg',
    'concor-5-mg.jpg',
    'ecosprin-75-mg-tablet.webp',
    'fexo-120-mg.webp',
    'gaviscon-liquid-150-ml.jpeg',
    'losartan-50-mg.jpeg',
    'monas-10-mg.webp',
    'motigut-10-mg.jpg',
    'napa-500-mg.webp',
    'napa-extend-665-mg.webp',
    'nexium-20-mg.jpeg',
    'ors-saline.jpg',
    'salbutamol-inhaler.webp',
    'savlon-antiseptic-cream.webp',
    'seclo-20-mg.webp',
    'serlift-50-mg.webp',
    'zithromax-500.jpg',
  };

  Widget buildFallback() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: [Color(0xFFF8FFFC), Color(0xFFE8F7F0)],
      ),
    ),
    child: Center(
      child: Icon(Icons.medication_outlined, size: 36, color: green),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final uri = Uri.tryParse(imageUrl);
    final parts = uri?.pathSegments ?? const <String>[];
    final file = parts.isNotEmpty ? parts.last : '';
    if (parts.length >= 2 && parts[parts.length - 2] == 'medicine' &&
        _bundledPhotos.contains(file)) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.asset('assets/images/catalogue_$file',
          fit: fit, width: double.infinity, height: double.infinity,
          errorBuilder: (_, _, _) => buildFallback(),
        ),
      );
    }
    if (imageUrl.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: buildFallback(),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: Colors.white,
        child: Image.network(
          imageUrl,
          width: double.infinity,
          height: double.infinity,
          fit: fit,
          errorBuilder: (context, error, stackTrace) => buildFallback(),
        ),
      ),
    );
  }
}
