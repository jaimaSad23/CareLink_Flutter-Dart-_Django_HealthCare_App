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
          color: const Color(0xFF0A5C49).withValues(alpha: .10),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Material(
          color: Colors.white.withValues(alpha: .80),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: const BorderSide(color: Color(0xEFFFFFFF)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: 60,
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
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  colors: [
                                    Color(0xFF0FA37F),
                                    Color(0xFF005D55),
                                  ],
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: const Color(0xFFE3F6EE),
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
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
