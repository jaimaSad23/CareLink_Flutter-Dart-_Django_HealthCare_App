import 'dart:ui';

import 'package:flutter/material.dart';

import '../../features/cart/presentation/widgets/cart_icon.dart';
import '../../features/home/presentation/pages/patient_profile_hub.dart';
import '../theme/carelink_colors.dart';
import 'notification_icon.dart';

class PatientHeader extends StatelessWidget {
  const PatientHeader({super.key, this.onProfileUpdated, this.onProfilePage = false, this.profilePhoto});
  final VoidCallback? onProfileUpdated;
  final bool onProfilePage;
  final ImageProvider? profilePhoto;

  Widget _glassCapsule({required Widget child}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.9)),
            boxShadow: [
              BoxShadow(
                color: green.withValues(alpha: 0.06),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.transparent,
        child: SizedBox(
          height: 58,
          child: Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Image.asset(
                    'assets/images/carelink_logo.png',
                    width: 170,
                    height: 50,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                    errorBuilder: (_, _, _) => const Text(
                      'CareLink',
                      style: TextStyle(color: navy, fontWeight: FontWeight.w800, fontSize: 24),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _glassCapsule(child: const CartIcon(width: 34)),
              const SizedBox(width: 8),
              _glassCapsule(child: const NotificationIcon()),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: onProfilePage
                    ? null
                    : () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(builder: (_) => const PatientProfileHub()),
                        );
                        if (context.mounted) onProfileUpdated?.call();
                      },
                child: _glassCapsule(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        radius: 17,
                        backgroundColor: mint,
                        foregroundImage: profilePhoto,
                        child: profilePhoto == null
                            ? const Icon(Icons.person_rounded, color: green, size: 22)
                            : null,
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.keyboard_arrow_down_rounded, color: muted, size: 18),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}
