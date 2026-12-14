import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/voice_service.dart';
import '../../../../core/voice/emergency_contacts.dart';
import '../../../../core/voice/emergency_support.dart';
import '../../../../core/voice/phone_caller.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../../data/ai_chat_service.dart';
import '../../data/ai_chat_store.dart';
import '../../../../core/voice/voice_vocabulary.dart';
import '../../../labs/data/lab_api_service.dart';
import '../../../cart/data/lab_cart_service.dart';
import '../../../cart/data/medicine_cart_service.dart';
import '../../../../core/network/auth_session.dart';
import '../../domain/chat_message.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/assistant_robot.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_action_panel.dart';
import '../widgets/emergency_call_panel.dart';
import 'chat_history_page.dart';
import '../widgets/chat_receipt_card.dart';
import '../../../doctors/data/doctor_api_service.dart';
import '../../../payments/domain/payment_details.dart';
import '../../../payments/presentation/pages/payment_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class AIAssistantPage extends StatefulWidget {
  const AIAssistantPage({super.key, this.initialMessage});

  final String? initialMessage;

  @override
  State<AIAssistantPage> createState() => _AIAssistantPageState();
}

class _AIAssistantPageState extends State<AIAssistantPage> {
  final _scrollController = ScrollController();
  // The conversation lives in AIChatStore so it survives tab switches.
  List<ChatMessage> get _messages => AIChatStore.messages;
  String? get _sessionId => AIChatStore.sessionId;
  set _sessionId(String? value) => AIChatStore.sessionId = value;
  bool get _busy => AIChatStore.busy;
  set _busy(bool value) => AIChatStore.busy = value;
  bool _actionBusy = false;
  String? _autoOpenedCheckout;
  int? _pickedChatSlot;
  String? _pickedChatMessage;
  String? _error;
  String? _failedText;
  String? _failedLabel;
  File? _failedAttachment;
  int _composerVersion = 0;
  bool _emergencyPending = false;
  bool _emergencyAutoCall = false;
  int _emergencyVersion = 0;
  bool _dialerOpening = false;

  @override
  void initState() {
    super.initState();
    AIChatStore.ensureAccount();
    AIChatStore.revision.addListener(_storeChanged);
    _loadVoiceVocabulary();
    if (_messages.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
    final initialMessage = widget.initialMessage?.trim();
    if (initialMessage != null && initialMessage.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _send(initialMessage, null);
        }
      });
    }
  }

  @override
  void dispose() {
    AIChatStore.revision.removeListener(_storeChanged);
    VoiceService.instance.stop();
    _scrollController.dispose();
    super.dispose();
  }

  /// Teaches speech recognition the names it should expect (doctors,
  /// specialties, hospitals, lab tests) so they are heard correctly.
  Future<void> _loadVoiceVocabulary() async {
    final terms = <String>[];
    try {
      for (final d in await DoctorApiService.getDoctors()) {
        terms
          ..add(d.fullName.replaceFirst(RegExp(r'^(?:Prof\.?\s+)?Dr\.?\s+'), ''))
          ..add(d.specialty)
          ..add(d.hospital);
      }
    } catch (_) {}
    try {
      final catalogue = await LabApiService.catalogue();
      terms.addAll(catalogue.tests.map((t) => t.name));
    } catch (_) {}
    VoiceVocabulary.setTerms(terms);
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  void _maybeRead(ChatMessage reply) {
    if (VoiceService.instance.autoRead.value && reply.text.trim().isNotEmpty) {
      VoiceService.instance.speak(reply.id, reply.text);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    });
  }

  void _newChat() {
    if (_busy || _actionBusy) return;
    VoiceService.instance.stop();
    setState(() {
      AIChatStore.reset();
      _emergencyPending = false;
      _error = null;
      _failedText = null;
      _failedAttachment = null;
      _composerVersion++;
    });
  }

  /// Shows 999 and the family numbers. [autoCall] starts a short countdown
  /// after which 999 is called automatically (life-threatening messages).
  void _showEmergency({bool autoCall = false}) {
    if (!mounted) return;
    setState(() {
      _emergencyPending = true;
      _emergencyAutoCall = autoCall;
      _emergencyVersion++;
    });
  }

  static final _stopWords = RegExp(
    r'^(?:please )?(?:stop|stop it|stop talking|stop speaking|stop reading|be quiet|quiet|shut up|silence|enough|চুপ|চুপ করো|থামো|থামুন)[.!]?$',
    caseSensitive: false,
  );
  static final _muteWords = RegExp(
    r'^(?:please )?(?:mute|replies off|turn off (?:voice|replies|reading)|don.?t read|stop reading replies)[.!]?$',
    caseSensitive: false,
  );
  static final _unmuteWords = RegExp(
    r'^(?:please )?(?:unmute|replies on|read (?:replies|aloud|it|that)(?: out)?|turn on (?:voice|replies|reading)|speak (?:replies|out loud))[.!]?$',
    caseSensitive: false,
  );

  /// Voice controls handled on the phone: stop / mute / unmute reading.
  bool _voiceControl(String text) {
    final t = text.trim();
    final voice = VoiceService.instance;
    if (_stopWords.hasMatch(t)) {
      voice.stop();
      return true;
    }
    if (_muteWords.hasMatch(t)) {
      voice.stop();
      voice.autoRead.value = false;
      _appendLocal('Okay, I will not read replies aloud.');
      return true;
    }
    if (_unmuteWords.hasMatch(t)) {
      voice.autoRead.value = true;
      final last = _messages.lastWhere(
        (m) => m.sender == MessageSender.assistant,
        orElse: () => ChatMessage.thinking(),
      );
      if (last.text.trim().isNotEmpty && last.sender == MessageSender.assistant) {
        voice.speak(last.id, last.text);
      }
      return true;
    }
    return false;
  }

  /// "Call my mother" / "আম্মুকে কল করো": rings the saved family number.
  Future<void> _callFamily(String target, String said) async {
    setState(() {
      _messages.add(ChatMessage.user(text: said, sessionId: _sessionId));
    });
    _scrollToBottom();
    final contacts = await EmergencyContacts.load(refresh: true);
    final contact = EmergencyContacts.match(target, contacts);
    if (!mounted) return;
    if (contact == null) {
      _appendLocal(
        contacts.isEmpty
            ? 'No family phone numbers are saved yet. Add them in Profile › Family Care Hub, then say “call my mother”.'
            : 'I could not find “$target” in your family contacts. Saved numbers: ${contacts.map((c) => '${c.name} (${c.relationship})').join(', ')}.',
      );
      return;
    }
    VoiceService.instance.stop();
    VoiceService.instance.cancelListening();
    _appendLocal('Calling ${contact.name} (${contact.relationship}) at ${contact.phone}…');
    final ok = await PhoneCaller.call(contact.phone);
    if (!ok && mounted) {
      _appendLocal('Could not start the call. Please dial ${contact.phone} from your phone app.');
    }
  }

  Future<void> _dialEmergency() async {
    if (_dialerOpening) return;
    _dialerOpening = true;
    // Do not wait for the network or speech services before opening the dialer.
    VoiceService.instance.stop();
    VoiceService.instance.cancelListening();
    try {
      final opened = await EmergencySupport.callNow();
      if (!opened && mounted) {
        _appendLocal(
          'Could not start the call. Please use your phone app to call 999 now.',
        );
      }
    } finally {
      _dialerOpening = false;
    }
  }

  Future<void> _openDoctorPayment(ChatMessage prompt) async {
    if (!mounted || _busy || _actionBusy || prompt.sessionId != _sessionId) return;
    final latest = _messages.lastIndexWhere((m) => m.sender == MessageSender.assistant && !m.id.startsWith('local-'));
    if (latest < 0 || _messages[latest].id != prompt.id) return;
    final a = prompt.actions;
    final reference = a['checkout_id']?.toString() ?? '';
    final amount = double.tryParse('${a['fee']}');
    if (reference.isEmpty || amount == null || !amount.isFinite || amount < 0 || a['doctor_payment_stage'] == null) return;
    final session = _sessionId;
    final epoch = AuthSession.generation;
    final previous = a['payment_choice']?.toString() ?? '';
    final wallet = const ['bkash', 'nagad', 'rocket'].contains(previous);
    setState(() => _actionBusy = true);
    try {
      await VoiceService.instance.stop();
      if (!mounted || AuthSession.generation != epoch) return;
      final result = await showModalBottomSheet<ChatMessage>(
        context: context,
        isScrollControlled: true,
        isDismissible: false,
        enableDrag: false,
        useSafeArea: true,
        builder: (sheetContext) => FractionallySizedBox(
          heightFactor: .96,
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: PostLoginBackground(
              child: PaymentPage<ChatMessage>(
                initialMethod: wallet ? 'wallet' : previous,
                initialWallet: wallet ? previous : 'bkash',
                onlinePaymentUnavailableReason: 'Online payment is not connected. No money will be charged and no online appointment can be submitted.',
                confirmLabel: 'Confirm Payment & Booking',
                details: PaymentDetails(
                  title: '${a['doctor_name'] ?? 'Doctor consultation'}',
                  subtitle: "${a['specialty'] ?? ''}\n${a['day']} · ${a['time']}\n${a['mode']}",
                  amount: amount,
                  amountLabel: 'Consultation Fee',
                  payLaterTitle: 'Pay at Consultation',
                  payLaterSubtitle: 'Arrange payment with the clinic or doctor.',
                ),
                onConfirm: (selection) async {
                  AuthSession.check(epoch);
                  final choice = selection.method == 'wallet' ? selection.walletProvider : selection.method;
                  final response = await AIChatService.sendMessage(query: 'checkout payment $reference $choice', sessionId: session);
                  AuthSession.check(epoch);
                  final receipt = response.actions['receipt'];
                  if (response.sessionId != session || response.actions['checkout_error'] == true || receipt is! Map || receipt['type'] != 'appointment' || response.actions['completed_checkout_id'] != reference) {
                    throw AIChatException(response.text);
                  }
                  // The server has already saved the receipt and command in chat history.
                  if (_sessionId == session && !_messages.any((m) => m.id == response.id)) {
                    const labels = {'pay_later': 'Pay at consultation', 'bkash': 'bKash', 'nagad': 'Nagad', 'rocket': 'Rocket', 'card': 'Card'};
                    _messages.add(ChatMessage.user(text: 'Confirm checkout: ${labels[choice] ?? choice}', sessionId: session));
                    _messages.add(response);
                    AIChatStore.changed();
                  }
                  return response;
                },
              ),
            ),
          ),
        ),
      );
      if (mounted && result != null && AuthSession.generation == epoch) _maybeRead(result);
    } finally {
      if (mounted) {
        setState(() => _actionBusy = false);
        _scrollToBottom();
      }
    }
  }

  Future<void> _send(
    String text,
    File? attachment, {
    String? displayText,
    bool possibleEmergency = false,
  }) async {
    if (attachment == null && displayText == null && _voiceControl(text)) {
      return;
    }
    final call = !possibleEmergency && EmergencySupport.wantsCall(text);
    final familyTarget = call || possibleEmergency
        ? null
        : EmergencyContacts.callTarget(text);
    if (familyTarget != null && attachment == null) {
      await _callFamily(familyTarget, displayText ?? text);
      return;
    }
    final nearNumber =
        !call &&
        (possibleEmergency || EmergencySupport.resemblesEmergencyNumber(text));
    final critical = !call && EmergencySupport.isCritical(text);
    if (call || nearNumber || critical) {
      // Handled on the phone at once; never waits for the network or the AI.
      if (!mounted) return;
      setState(() {
        _messages.add(
          ChatMessage.user(text: displayText ?? text, sessionId: _sessionId),
        );
      });
      if (attachment != null)
        _appendLocal(
          'Your attached image was not sent during this emergency request.',
        );
      _appendLocal(
        call
            ? 'Opening 999 now. Press the green call button on your phone\'s dialer, then tell them your location and what happened. Your family numbers below ring with one tap.'
            : nearNumber
            ? 'Did you mean to call 999? Tap the red Call 999 button, or call a family member below.'
            : 'This sounds life-threatening. I will open 999 in 5 seconds unless you cancel; then press the green call button. Keep someone with you.',
        actions: const {'emergency_call': true},
      );
      _showEmergency(autoCall: critical);
      if (call) await _dialEmergency();
      return;
    }
    if (EmergencySupport.mayBeEmergency(text)) {
      // Possibly urgent: show 999 and family numbers, and still ask the AI.
      _showEmergency();
    } else if (_emergencyPending && !_emergencyAutoCall && !_busy && !_actionBusy) {
      setState(() => _emergencyPending = false);
    }
    if (_busy || _actionBusy || (text.trim().isEmpty && attachment == null))
      return;
    // If the patient tapped a specific time and then speaks confirmation,
    // resolve that exact displayed slot rather than guessing from the list.
    final latest = _messages.lastIndexWhere((m) => m.sender == MessageSender.assistant && !m.id.startsWith('local-'));
    if (attachment == null && displayText == null && latest >= 0 &&
        _messages[latest].id == _pickedChatMessage && _pickedChatSlot != null &&
        RegExp(r'^(?:yes|yes please|okay|ok|confirm|book|book it|confirm appointment|book appointment|do it|go ahead|হ্যাঁ|ঠিক আছে|নিশ্চিত করো)[.!]?$' , caseSensitive: false).hasMatch(text.trim())) {
      displayText = text;
      text = 'book slot id $_pickedChatSlot';
    }
    _pickedChatSlot = null;
    _pickedChatMessage = null;
    VoiceService.instance.stop();
    final message = ChatMessage.user(
      text: displayText ?? text,
      attachmentPath: attachment?.path,
      isImage: attachment != null,
      sessionId: _sessionId,
    );
    final epoch = AuthSession.generation;
    setState(() {
      _busy = true;
      _error = null;
      _failedText = null;
      _failedAttachment = null;
      _messages.add(message);
    });
    _scrollToBottom();
    try {
      final reply = await AIChatService.sendMessage(
        query: text,
        attachment: attachment,
        sessionId: _sessionId,
      );
      // Saved even if the patient switched tabs meanwhile.
      if (epoch != AuthSession.generation) return;
      _sessionId = reply.sessionId;
      _messages.add(reply);
      AIChatStore.changed();
      if (reply.actions['cart_changed'] == 'lab') LabCartService.refreshBadge();
      if (reply.actions['cart_changed'] == 'medicine') MedicineCartService.refreshBadge();
      if (!mounted) return;
      if (reply.actions['emergency_call'] == true) {
        _showEmergency(autoCall: reply.actions['emergency_level'] == 'critical');
      }
      _maybeRead(reply);
      final checkout = reply.actions['checkout_id']?.toString();
      if (reply.actions['doctor_payment_stage'] == 'method' && checkout != null && checkout != _autoOpenedCheckout) {
        _autoOpenedCheckout = checkout;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _openDoctorPayment(reply);
        });
      }
    } catch (e) {
      _messages.remove(message);
      AIChatStore.changed();
      if (!mounted) return;
      setState(() {
        _error = e is AIChatException ? e.message : 'Could not reach the AI assistant. Check your connection and try again.';
        _failedText = text;
        _failedLabel = displayText;
        _failedAttachment = attachment;
      });
    } finally {
      _busy = false;
      AIChatStore.changed();
      if (mounted) _scrollToBottom();
    }
  }

  void _appendLocal(String text, {Map<String, dynamic> actions = const {}}) {
    final reply = ChatMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.assistant,
      text: text,
      actions: actions,
      timestamp: DateTime.now(),
      sessionId: _sessionId,
    );
    if (!mounted) {
      // The patient is on another tab: keep the message for when they return.
      _messages.add(reply);
      AIChatStore.changed();
      return;
    }
    setState(() => _messages.add(reply));
    _maybeRead(reply);
    _scrollToBottom();
  }

  Future<void> _openHistory() async {
    if (_busy || _actionBusy) return;
    await VoiceService.instance.stop();
    if (!mounted) return;
    final selected = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ChatHistoryPage(activeSessionId: _sessionId),
      ),
    );
    if (!mounted || selected == null) return;
    if (selected == '') {
      _newChat();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final messages = await AIChatService.fetchHistory(selected);
      if (!mounted) return;
      setState(() {
        _sessionId = selected;
        _messages
          ..clear()
          ..addAll(messages);
        _failedText = null;
        _failedAttachment = null;
        _composerVersion++;
      });
    } catch (e) {
      if (mounted)
        setState(
          () => _error = e is AIChatException
              ? e.message
              : 'Could not load chat history.',
        );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scrollToBottom();
      }
    }
  }

  /// Header shown above the conversation, as in the CareLink design. The quick
  /// actions and safety note are shown until the first message is sent.
  Widget _welcome() {
    final started = _messages.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            gradient: brandGradient,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AI Assistant',
                                style: TextStyle(
                                  color: navy,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                'Doctors • Labs • Medicines',
                                style: TextStyle(color: muted, fontSize: 10.5),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: started ? 10 : 18),
                    Text.rich(
                      TextSpan(
                        style: TextStyle(
                          color: navy,
                          fontSize: started ? 20 : 26,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          letterSpacing: -.4,
                        ),
                        children: const [
                          TextSpan(text: 'Hi, I’m your\n'),
                          TextSpan(
                            text: 'CareLink',
                            style: TextStyle(color: green),
                          ),
                          TextSpan(text: ' Assistant'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Ask about your health, share a prescription or report, or get guidance anytime.',
                      style: TextStyle(color: muted, fontSize: 12.5, height: 1.45),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AssistantRobot(size: started ? 92 : (MediaQuery.sizeOf(context).width < 355 ? 112 : 136)),
            ],
          ),
          if (!started) ...[
            const SizedBox(height: 18),
            Row(
              children: [
                _QuickTile(
                  icon: Icons.contact_support_outlined,
                  label: 'Ask a Health\nQuestion',
                  onTap: () => _send('I have a health question.', null),
                ),
                const SizedBox(width: 8),
                _QuickTile(
                  icon: Icons.document_scanner_outlined,
                  label: 'Share\nPrescription',
                  onTap: () =>
                      Navigator.of(context).pushNamed('/upload-prescription'),
                ),
                const SizedBox(width: 8),
                _QuickTile(
                  icon: Icons.science_outlined,
                  label: 'Understand\nLab Report',
                  onTap: () =>
                      _send('Help me understand my lab report.', null),
                ),
                const SizedBox(width: 8),
                _QuickTile(
                  icon: Icons.medication_outlined,
                  label: 'Medicine\nInformation',
                  onTap: () =>
                      _send('I want information about a medicine.', null),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.white),
              ),
              child: Row(
                children: [
                  const Icon(Icons.verified_user_outlined, color: green, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        style: const TextStyle(
                          color: navy,
                          fontSize: 12.5,
                          height: 1.45,
                        ),
                        children: [
                          const TextSpan(
                            text:
                                'AI guidance is not a diagnosis. Verify prescriptions with a pharmacist. In an emergency ',
                          ),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: GestureDetector(
                              onTap: _dialEmergency,
                              child: const Text(
                                'call 999.',
                                style: TextStyle(
                                  color: green,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        automaticallyImplyLeading: false,
        showLogo: true,
        title: const SizedBox.shrink(),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: VoiceService.instance.autoRead,
            builder: (context, on, _) => IconButton(
              tooltip: on
                  ? 'Auto voice replies: on'
                  : 'Auto voice replies: off',
              onPressed: () {
                VoiceService.instance.autoRead.value = !on;
                if (on) VoiceService.instance.stop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 2),
                    content: Text(
                      on
                          ? 'Replies will not be read aloud.'
                          : 'New replies will be read aloud.',
                    ),
                  ),
                );
              },
              icon: Icon(
                on
                    ? Icons.record_voice_over_rounded
                    : Icons.voice_over_off_rounded,
                color: on ? green : null,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Chat history',
            onPressed: _busy || _actionBusy ? null : _openHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'New chat',
            onPressed: _busy || _actionBusy ? null : _newChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: PostLoginBackground(
        child: SafeArea(
          top: false,
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      controller: _scrollController,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                      itemCount: _messages.length + 1 + (_busy ? 1 : 0),
                      itemBuilder: (context, row) {
                        if (row == 0) return _welcome();
                        final index = row - 1;
                        if (index >= _messages.length)
                          return ChatBubble(message: ChatMessage.thinking());
                        final msg = _messages[index];
                        final latestServer = _messages.lastIndexWhere(
                          (m) =>
                              m.sender == MessageSender.assistant &&
                              !m.id.startsWith('local-'),
                        );
                        final latestEmergency = _messages.lastIndexWhere(
                          (m) => m.actions['emergency_call'] == true,
                        );
                        return Column(
                          key: ValueKey(msg.id),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (index == 0) const _DayDivider(label: 'Today'),
                            ChatBubble(message: msg),
                            if (msg.actions['receipt'] is Map)
                              ChatReceiptCard(
                                data: Map<String, dynamic>.from(
                                  msg.actions['receipt'] as Map,
                                ),
                              ),
                            if (msg.sender == MessageSender.assistant &&
                                msg.actions['emergency_call'] == true &&
                                (!_emergencyPending ||
                                    index != latestEmergency))
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  42,
                                  0,
                                  6,
                                  12,
                                ),
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFFB42318),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    minimumSize: const Size(0, 48),
                                  ),
                                  onPressed: _dialEmergency,
                                  icon: const Icon(Icons.phone_in_talk_rounded),
                                  label: const Text('Call 999 • Emergency'),
                                ),
                              ),
                            if (msg.sender == MessageSender.assistant &&
                                (msg.actions.keys.any(
                                      (key) => key != 'emergency_call',
                                    ) ||
                                    (msg.medicines?.isNotEmpty ?? false)))
                              ChatActionPanel(
                                key: ValueKey('actions-${msg.id}'),
                                message: msg,
                                enabled:
                                    !_busy &&
                                    !_actionBusy &&
                                    index == latestServer &&
                                    latestEmergency < index,
                                onSlotPicked: (slot) {
                                  _pickedChatMessage = msg.id;
                                  _pickedChatSlot = slot;
                                },
                                onSay: (text) => _send(text, null),
                                onOpenPayment: () => _openDoctorPayment(msg),
                                onSelection: (command, label) =>
                                    _send(command, null, displayText: label),
                                onBusy: (value) {
                                  if (mounted)
                                    setState(() => _actionBusy = value);
                                },
                                onResult: (text, [receipt]) {
                                  if (!mounted || _sessionId != msg.sessionId)
                                    return;
                                  _appendLocal(
                                    text,
                                    actions: receipt == null
                                        ? const {}
                                        : {'receipt': receipt},
                                  );
                                },
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _error!,
                              style: const TextStyle(
                                color: danger,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          if (_failedText != null)
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () => _send(
                                      _failedText!,
                                      _failedAttachment,
                                      displayText: _failedLabel,
                                    ),
                              child: const Text('Retry'),
                            ),
                        ],
                      ),
                    ),
                  if (_emergencyPending)
                    EmergencyCallPanel(
                      key: ValueKey('emergency-$_emergencyVersion'),
                      autoCall: _emergencyAutoCall,
                      onCall999: _dialEmergency,
                      onDismiss: () => setState(() {
                        _emergencyPending = false;
                        _emergencyAutoCall = false;
                      }),
                    ),
                  ChatInputBar(
                    key: ValueKey(_composerVersion),
                    isBusy: _busy || _actionBusy,
                    onSendMessage: _send,
                    onPossibleEmergency: (text) =>
                        _send(text, null, possibleEmergency: true),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : SafeArea(
              top: false,
              child: PatientBottomNavigation(selectedTab: 'AI Assistant'),
            ),
    );
  }
}

/// One of the four shortcut tiles under the assistant greeting.
class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Material(
      color: const Color(0xE5EAF9F1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Colors.white),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(6, 14, 6, 12),
          child: Column(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: mint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: green, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: const TextStyle(
                  color: navy,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DayDivider extends StatelessWidget {
  const _DayDivider({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: const TextStyle(color: muted, fontSize: 11.5),
        ),
      ),
    ),
  );
}
