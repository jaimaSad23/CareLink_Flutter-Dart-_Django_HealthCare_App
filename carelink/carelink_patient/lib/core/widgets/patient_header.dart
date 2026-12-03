import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';
import 'notification_icon.dart';
import '../../features/cart/presentation/widgets/cart_icon.dart';
import '../../features/home/presentation/pages/patient_profile_page.dart';

class PatientHeader extends StatelessWidget {
  const PatientHeader({super.key, this.onProfileUpdated});
  final VoidCallback? onProfileUpdated;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: pageBackground,
    child: SizedBox(
      height: 48,
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Image.asset(
                'assets/images/carelink_logo.png',
                width: 165,
                height: 48,
                fit: BoxFit.contain,
                alignment: Alignment.centerLeft,
                errorBuilder: (_, _, _) => const Text(
                  'CareLink',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const CartIcon(width: 34),
          const SizedBox(width: 10),
          const NotificationIcon(),
          const SizedBox(width: 10),
          InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () async {
              final updated = await Navigator.of(context).push<bool>(
                MaterialPageRoute(builder: (_) => const PatientProfilePage()),
              );
              if (context.mounted && updated == true) onProfileUpdated?.call();
            },
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: mint,
                  child: Icon(Icons.person_rounded, color: green, size: 22),
                ),
                Icon(Icons.keyboard_arrow_down_rounded, color: muted, size: 18),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
