import 'package:flutter_test/flutter_test.dart';
import '../lib/core/voice/emergency_support.dart';

void main() {
  test('Misheard numbers offer help, never auto-open dialer', () {
    for (final text in ['online 99', 'online Aata', 'on line 99', '99', '999', 'nine nine', 'call 99', '৯৯৯', 'অনলাইন ৯৯']) {
      expect(EmergencySupport.mayBeEmergency(text), isTrue, reason: text);
      expect(EmergencySupport.wantsCall(text), isFalse, reason: text);
    }
  });
  test('Explicit commands request the system dialer', () {
    for (final text in ['call 999', 'Call nine nine nine', 'dial 9 9 9', 'call triple nine', '৯৯৯ কল করো', 'নয় নয় নয় কল করো']) {
      expect(EmergencySupport.wantsCall(text), isTrue, reason: text);
    }
  });
  test('Ordinary medical and booking quantities are not emergency commands', () {
    for (final text in ['99 mg', '999 taka', 'doctor 999', 'online appointment', 'I have a fever of 99 degrees', 'do not call 999']) {
      expect(EmergencySupport.wantsCall(text), isFalse, reason: text);
      expect(EmergencySupport.mayBeEmergency(text), isFalse, reason: text);
    }
  });
  test('Urgent symptom phrases offer emergency help', () {
    for (final text in ["I can't breathe", 'severe chest pain', 'extremely sick', 'শ্বাস নিতে পারছি না']) {
      expect(EmergencySupport.mayBeEmergency(text), isTrue, reason: text);
      expect(EmergencySupport.wantsCall(text), isFalse, reason: text);
    }
  });
}
