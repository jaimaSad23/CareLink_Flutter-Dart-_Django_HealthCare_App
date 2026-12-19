import 'package:flutter/material.dart';

import '../theme/carelink_colors.dart';
import '../voice/emergency_support.dart';

/// Red 999 button in the top header, next to the notification bell.
/// One tap starts the 999 call through [EmergencySupport.callNow], the same
/// call path the AI assistant's emergency panel uses.
class EmergencyCallButton extends StatelessWidget {
  const EmergencyCallButton({super.key, this.size = 23, this.width = 44});

  final double size;
  final double width;

  Future<void> _call(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final started = await EmergencySupport.callNow();
    if (!started) {
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Could not start the call. Dial 999 from your phone.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: 40,
    child: Tooltip(
      message: 'Call 999',
      child: Center(
        child: Material(
          color: danger,
          shape: const CircleBorder(),
          elevation: 2,
          shadowColor: danger.withValues(alpha: .45),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => _call(context),
            child: SizedBox(
              width: size + 11,
              height: size + 11,
              child: Icon(
                Icons.call_rounded,
                color: Colors.white,
                size: size - 4,
                semanticLabel: 'Call 999',
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
