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
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(19),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
      child: Material(
        color: glassMint.withValues(alpha: .86),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(19),
          side: const BorderSide(color: Color(0xDFFFFFFF)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 56,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Theme(
              data: Theme.of(context).copyWith(
                iconButtonTheme: IconButtonThemeData(
                  style: ButtonStyle(
                    overlayColor: WidgetStateProperty.resolveWith(
                      (states) =>
                          states.contains(WidgetState.pressed) ||
                              states.contains(WidgetState.hovered)
                          ? mintPressed.withValues(alpha: .30)
                          : null,
                    ),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Image.asset(
                        'assets/images/carelink_logo.png',
                        width: 136,
                        height: 38,
                        fit: BoxFit.contain,
                        alignment: Alignment.centerLeft,
                        errorBuilder: (_, __, ___) => const Text(
                          'CareLink',
                          style: TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const CartIcon(width: 44, size: 23),
                  const NotificationIcon(width: 44, size: 23),
                  const SizedBox(width: 2),
                  Tooltip(
                    message: 'Profile',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(22),
                      splashColor: mintPressed.withValues(alpha: .30),
                      highlightColor: mintPressed.withValues(alpha: .28),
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
                          child: CircleAvatar(
                            radius: 16,
                            backgroundColor: const Color(0xFFC8EBDD),
                            foregroundImage: profilePhoto,
                            child: profilePhoto == null
                                ? const Icon(
                                    Icons.person_outline_rounded,
                                    color: deepMint,
                                    size: 21,
                                  )
                                : null,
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
