import 'package:flutter/material.dart';

import '../../../../core/network/cached_network_image.dart';
import '../../../../core/theme/carelink_colors.dart';

/// Medicine photo. Every photo is served by the backend from one folder
/// (media/medicine); the app asks for a resized copy and keeps it on disk,
/// so after the first view photos appear instantly, even offline.
class MedicineImage extends StatelessWidget {
  const MedicineImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.label,
    this.subtitle,
    this.size = MedicinePhotoSize.card,
  });

  final String imageUrl;
  final BoxFit fit;
  final String? label;
  final String? subtitle;
  final MedicinePhotoSize size;

  /// The resized photo URL the backend serves (e.g. ...napa.webp?w=320).
  static String sized(String url, [MedicinePhotoSize size = MedicinePhotoSize.card]) {
    final uri = Uri.tryParse(url);
    if (uri == null || url.isEmpty || !uri.path.contains('/media/medicine/')) {
      return url;
    }
    return uri
        .replace(queryParameters: {...uri.queryParameters, 'w': '${size.width}'})
        .toString();
  }

  /// Starts downloading card-size photos in the background.
  static void warm(Iterable<String> urls) =>
      DiskImageCache.warm(urls.map((u) => sized(u)));

  Widget buildFallback() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(colors: [Color(0xFFF8FFFC), Color(0xFFE8F7F0)]),
    ),
    child: const Center(
      child: Icon(Icons.medication_outlined, size: 36, color: green),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (imageUrl.isEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: buildFallback(),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: Colors.white,
        child: Image(
          image: CachedNetworkImage(sized(imageUrl, size)),
          width: double.infinity,
          height: double.infinity,
          fit: fit,
          gaplessPlayback: true,
          frameBuilder: (context, child, frame, sync) => sync
              ? child
              : AnimatedOpacity(
                  opacity: frame == null ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: child,
                ),
          errorBuilder: (_, _, _) => buildFallback(),
        ),
      ),
    );
  }
}

enum MedicinePhotoSize {
  thumb(160),
  card(320),
  large(640);

  const MedicinePhotoSize(this.width);
  final int width;
}
