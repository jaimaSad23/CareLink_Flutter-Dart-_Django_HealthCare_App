import 'dart:ui';

import 'package:flutter/material.dart';

import '../../features/cart/presentation/widgets/cart_icon.dart';
import '../../features/home/presentation/pages/patient_profile_hub.dart';
import '../theme/carelink_colors.dart';
import 'notification_icon.dart';

class PatientHeader extends StatelessWidget {
  const PatientHeader({
    super.key,
    this.onProfileUpdated,
    this.onProfilePage = false,
    this.profilePhoto,
  });

  final VoidCallback? onProfileUpdated;
  final bool onProfilePage;
  final ImageProvider? profilePhoto;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0A5C49).withValues(alpha: .12),
          blurRadius: 24,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: Colors.white.withValues(alpha: .84),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xEFFFFFFF)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 64,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(child: Align(alignment: Alignment.centerLeft, child: Image.asset(
                    'assets/images/carelink_logo.png',
                    width: 138,
                    height: 40,
                    fit: BoxFit.contain,
                    alignment: Alignment.centerLeft,
                    errorBuilder: (_, __, ___) => const Text(
                      'CareLink',
                      style: TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                  ))),
                  Container(
                    width: 1,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 10),
                    color: cardBorder,
                  ),
                  const CartIcon(width: 44, size: 23),
                  const NotificationIcon(width: 44, size: 23),
                  const SizedBox(width: 2),
                  Tooltip(
                    message: 'Profile',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      splashColor: mintPressed.withValues(alpha: .24),
                      highlightColor: mintPressed.withValues(alpha: .16),
                      onTap: onProfilePage
                          ? null
                          : () async {
                              await Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) => const PatientProfileHub(),
                                ),
                              );
                              if (context.mounted) onProfileUpdated?.call();
                            },
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: green, width: 2),
                              color: Colors.white,
                            ),
                            child: CircleAvatar(
                              backgroundColor: const Color(0xFFEFFAF5),
                              foregroundImage: profilePhoto,
                              child: profilePhoto == null
                                  ? const Icon(
                                      Icons.person_outline_rounded,
                                      color: deepMint,
                                      size: 20,
                                    )
                                  : null,
                            ),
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
