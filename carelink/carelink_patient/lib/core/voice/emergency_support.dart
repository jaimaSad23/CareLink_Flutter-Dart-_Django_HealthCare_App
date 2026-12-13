import 'package:url_launcher/url_launcher.dart';

import 'phone_caller.dart';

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
      ).hasMatch(normalize(input)) ||
      RegExp(
        r'^(?:(?:please|hey|ok|okay) )?(?:(?:can you|could you) )?(?:call|dial|ring|get) (?:an |the |me an |me the )?(?:ambulance|emergency(?: services)?)(?: (?:now|please|for me|quickly|immediately)){0,2}$',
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

  /// Life-threatening wording: the app starts calling 999 after a short,
  /// cancellable countdown. Other urgent wording only shows the call options.
  static bool isCritical(String input) {
    final s = normalize(input);
    return wantsCall(s) ||
        RegExp(
          r"\b(?:can't breathe|cannot breathe|unable to breathe|not breathing|stopped breathing|unconscious|not waking up|won't wake up|passed out|collapsed|heart attack|crushing chest pain|severe chest pain|stroke|seizure|fitting|heavy bleeding|bleeding (?:heavily|a lot)|overdose|poisoned|swallowed poison|suicidal|kill myself|end my life|need an ambulance|call an ambulance|choking)\b",
        ).hasMatch(s) ||
        RegExp(
          r'শ্বাস নিতে পারছি না|শ্বাস নিচ্ছে না|অজ্ঞান|প্রচণ্ড বুকে ব্যথা|অতিরিক্ত রক্তপাত|অ্যাম্বুলেন্স|স্ট্রোক|খিঁচুনি',
        ).hasMatch(s);
  }

  static const String emergencyNumber = '999';

  /// Starts the 999 call as far as any app is allowed to.
  ///
  /// Android and iOS block apps from placing calls to emergency numbers;
  /// a direct-call request for 999 is either turned into the dialer or
  /// silently dropped on some phones. So CareLink opens the phone's dialer
  /// with 999 already entered: one tap on the green button connects.
  /// Asks Android to place the call directly first (same path as family
  /// calls). Android only lets the built-in phone app place emergency calls,
  /// so on most phones the system answers by showing its dialer with 999
  /// filled in; if the request fails outright we open the dialer ourselves.
  static Future<bool> callNow() async {
    if (await PhoneCaller.call(emergencyNumber)) return true;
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
