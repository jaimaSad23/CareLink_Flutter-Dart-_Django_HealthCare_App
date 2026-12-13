import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Places phone calls straight away (the phone starts ringing) instead of
/// opening the dialer. Needs the CALL_PHONE permission, which the plugin asks
/// for the first time.
///
/// Android and iOS never let an app auto-dial a number the SIM treats as an
/// emergency number (999 in Bangladesh): for those the system shows its own
/// emergency dialer with the number filled in. Family numbers ring directly.
abstract final class PhoneCaller {
  static String clean(String number) =>
      number.replaceAll(RegExp(r'[^\d+*#]'), '');

  static Future<bool> call(String number) async {
    final target = clean(number);
    if (target.isEmpty) return false;
    try {
      final placed = await FlutterPhoneDirectCaller.callNumber(target);
      if (placed == true) return true;
    } catch (_) {
      // Permission refused or no telephony: fall back to the dialer.
    }
    try {
      return await launchUrl(
        Uri(scheme: 'tel', path: target),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
