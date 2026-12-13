import 'package:flutter_phone_direct_caller/flutter_phone_direct_caller.dart';
import 'package:url_launcher/url_launcher.dart';

/// Bangladesh emergency access. No network or AI dependency.
abstract final class EmergencySupport {
  static String normalize(String input) => input
      .toLowerCase()
      .replaceAll('’', "'")
      .replaceAll('৯', '9')
      .replaceAll(
        RegExp(r'(?:নয়|নয়|নাইন)[\s-]+(?:নয়|নয়|নাইন)[\s-]+(?:নয়|নয়|নাইন)'),
        '999',
      )
      .replaceAll(RegExp(r'\btriple[\s-]+nine\b'), '999')
      .replaceAll(RegExp(r'\bnine[\s-]+nine[\s-]+nine\b'), '999')
      .replaceAll(RegExp(r'(?<![0-9])9[\s-]+9[\s-]+9(?![0-9])'), '999')
      .replaceAll(RegExp(r'[.!?,]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static bool wantsCall(String input) =>
      RegExp(
        r'^(?:(?:please|can you|could you) )?(?:(?:call|dial|ring) (?:the emergency number )?999(?: (?:now|please|for me)){0,2}|999 (?:call|dial))$',
      ).hasMatch(normalize(input)) ||
      RegExp(
        r'^(?:দয়া করে |দয়া করে )?(?:999(?: এ| নম্বরে)? (?:কল|ফোন) কর(?:ো|ুন)?|(?:কল|ফোন) কর(?:ো|ুন)? 999)$',
      ).hasMatch(normalize(input));

  /// A possible misheard emergency number is an invitation to confirm,
  /// never authorization to place a call or open the dialer automatically.
  static bool resemblesEmergencyNumber(String input) {
    final s = normalize(input);
    if (const [
      '999',
      '99',
      '9 9',
      'nine nine',
      'নয় নয়',
      'নয় নয়',
      'নাইন নাইন',
    ].contains(s))
      return true;
    // Narrow, observed speech-recognition errors. Keep ordinary medical
    // quantities (99 mg, 999 taka, doctor 999) out of this path.
    if (RegExp(
      r'^(?:online|on line|all nine|call nine|কল নাইন|অনলাইন) (?:99|999|9|nine|nine nine|aata|ata|আটা)$',
    ).hasMatch(s)) {
      return true;
    }
    if (RegExp(
      r'^(?:please )?(?:call|dial|ring|কল|ফোন) (?:99|9 9|nine nine|nine|999)(?: now| please| করো| করুন)?$',
    ).hasMatch(s)) {
      return true;
    }
    return RegExp(r'^(?:999|99)(?: এ| নম্বরে)? (?:কল|ফোন)(?: করো| করুন)?$')
        .hasMatch(s);
  }

  static bool mayBeEmergency(String input) {
    final s = normalize(input);
    return wantsCall(s) ||
        resemblesEmergencyNumber(s) ||
        RegExp(
          r"\b(?:can't breathe|cannot breathe|unable to breathe|severe (?:chest pain|breathing difficulty|bleeding)|crushing chest pain|difficulty breathing|struggling to breathe|unconscious|not breathing|passed out|stroke symptoms|overdose|heavy bleeding|suicidal|kill myself|extremely (?:sick|ill|unwell)|extreme(?:ly)? sick|very (?:sick|ill|unwell)|very severe symptoms|medical emergency|need an ambulance|call an ambulance)\b",
        ).hasMatch(s) ||
        RegExp(
          r'শ্বাস নিতে পারছি না|শ্বাসকষ্ট|অজ্ঞান|প্রচণ্ড বুকে ব্যথা|অতিরিক্ত রক্তপাত|খুব অসুস্থ|জরুরি সাহায্য|অ্যাম্বুলেন্স',
        ).hasMatch(s);
  }

  /// Number used by the Call button. 999 by default; for testing the direct
  /// call on a real phone, build with
  /// `--dart-define=CARELINK_EMERGENCY_NUMBER=<a phone you own>`.
  static const emergencyNumber = String.fromEnvironment(
    'CARELINK_EMERGENCY_NUMBER',
    defaultValue: '999',
  );

  /// Places the call straight away (the phone starts ringing) using the
  /// CALL_PHONE permission. Android and iOS do not let ordinary apps
  /// auto-dial numbers the SIM treats as emergency numbers (such as 999):
  /// for those the system shows its dialer with the number filled in and the
  /// person presses Call. If the direct call is refused, the dialer opens.
  static Future<bool> callNow() async {
    try {
      final placed = await FlutterPhoneDirectCaller.callNumber(emergencyNumber);
      if (placed == true) return true;
    } catch (_) {
      // Permission denied or no telephony: fall back to the dialer.
    }
    return openDialer();
  }

  /// Opens the system dialer with the number filled in.
  static Future<bool> openDialer() async {
    try {
      return await launchUrl(
        Uri(scheme: 'tel', path: emergencyNumber),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
