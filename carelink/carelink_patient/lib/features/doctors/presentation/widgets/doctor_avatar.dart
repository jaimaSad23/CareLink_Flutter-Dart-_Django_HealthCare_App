import '../../../../core/network/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../domain/doctor.dart';

class DoctorAvatar extends StatelessWidget {
  const DoctorAvatar({super.key, required this.doctor, required this.size});
  final Doctor doctor;
  final double size;
  @override
  Widget build(BuildContext context) {
    final photo = doctor.photoUrl;

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: size,
        height: size,
        color: const Color(0xFFE8F6F1),
        child: photo != null && photo.isNotEmpty
            ? Image(
                image: CachedNetworkImage(photo),
                fit: BoxFit.cover,
                errorBuilder: (_, error, _) {
                  assert(() {
                    debugPrint(
                      'CareLink doctor photo failed for ID ${doctor.id}: $error',
                    );
                    return true;
                  }());
                  return _fallbackAvatar();
                },
              )
            : _fallbackAvatar(),
      ),
    );
  }

  Widget _fallbackAvatar() {
    return const Icon(Icons.person_rounded, color: Color(0xFF7DBBAA), size: 54);
  }
}
