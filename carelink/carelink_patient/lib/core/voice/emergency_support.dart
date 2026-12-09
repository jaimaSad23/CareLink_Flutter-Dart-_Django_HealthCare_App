import 'package:url_launcher/url_launcher.dart';

/// Bangladesh emergency access. No network or AI dependency.
abstract final class EmergencySupport {
  static String normalize(String input) => input.toLowerCase()
      .replaceAll('’', "'")
      .replaceAll('৯', '9')
      .replaceAll(RegExp(r'\bnine[\s-]+nine[\s-]+nine\b'), '999')
      .replaceAll(RegExp(r'9\s+9\s+9'), '999')
      .replaceAll(RegExp(r'[.!?,]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ').trim();

  static bool wantsCall(String input) => RegExp(
    r'^(?:(?:please|can you|could you) )?(?:(?:call|dial|ring) (?:the emergency number )?999(?: (?:now|please|for me)){0,2}|999 (?:call|dial))$'
  ).hasMatch(normalize(input)) || RegExp(
    r'^(?:দয়া করে |দয়া করে )?(?:999(?: এ| নম্বরে)? (?:কল|ফোন) কর(?:ো|ুন)?|(?:কল|ফোন) কর(?:ো|ুন)? 999)$'
  ).hasMatch(normalize(input));

  static bool mayBeEmergency(String input) {
    final s = normalize(input);
    return wantsCall(s) || RegExp(
      r"\b(?:can't breathe|cannot breathe|unable to breathe|severe (?:chest pain|breathing difficulty|bleeding)|crushing chest pain|difficulty breathing|struggling to breathe|unconscious|not breathing|passed out|stroke symptoms|overdose|heavy bleeding|suicidal|kill myself|extremely (?:sick|ill|unwell)|extreme(?:ly)? sick|very (?:sick|ill|unwell)|very severe symptoms|medical emergency|need an ambulance|call an ambulance)\b"
    ).hasMatch(s) || RegExp(r'শ্বাস নিতে পারছি না|শ্বাসকষ্ট|অজ্ঞান|প্রচণ্ড বুকে ব্যথা|অতিরিক্ত রক্তপাত|খুব অসুস্থ|জরুরি সাহায্য|অ্যাম্বুলেন্স').hasMatch(s);
  }

  // Android ordinary apps cannot silently place emergency calls. Opening
  // tel: uses the system phone interface; the user completes the call.
  static Future<bool> openDialer() async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: '999'), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
