import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/voice_service.dart';
import '../../../../core/voice/emergency_support.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../../data/ai_chat_service.dart';
import '../../domain/chat_message.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/chat_action_panel.dart';
import 'chat_history_page.dart';
import '../../../doctors/data/doctor_api_service.dart';
import '../../../doctors/data/doctor_slot_service.dart';
import '../../../appointments/presentation/dialogs/appointment_confirmation.dart';

class AIAssistantPage extends StatefulWidget {
  const AIAssistantPage({super.key, this.initialMessage});

  final String? initialMessage;

  @override
  State<AIAssistantPage> createState() => _AIAssistantPageState();
}

class _AIAssistantPageState extends State<AIAssistantPage> {
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  String? _sessionId;
  bool _busy = false;
  bool _actionBusy = false;
  String? _error;
  String? _failedText;
  String? _failedLabel;
  File? _failedAttachment;
  int _composerVersion = 0;
  bool _emergencyPending = false;
  bool _dialerOpening = false;

  @override
  void initState() {
    super.initState();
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
    VoiceService.instance.stop();
    _scrollController.dispose();
    super.dispose();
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
      _messages.clear();
      _emergencyPending = false;
      _sessionId = null;
      _error = null;
      _failedText = null;
      _failedAttachment = null;
      _composerVersion++;
    });
  }

  Future<void> _dialEmergency() async {
    if (_dialerOpening) return;
    _dialerOpening = true;
    // Do not wait for the network or speech services before opening the dialer.
    VoiceService.instance.stop();
    VoiceService.instance.cancelListening();
    try {
      final opened = await EmergencySupport.openDialer();
      if (!opened && mounted) {
        _appendLocal(
          'Could not open the dialer. Please use your phone app to call 999 now.',
        );
      }
    } finally {
      _dialerOpening = false;
    }
  }

  Future<void> _send(
    String text,
    File? attachment, {
    String? displayText,
    bool possibleEmergency = false,
  }) async {
    final call = !possibleEmergency && EmergencySupport.wantsCall(text);
    final nearNumber =
        possibleEmergency || EmergencySupport.resemblesEmergencyNumber(text);
    final emergency = nearNumber || EmergencySupport.mayBeEmergency(text);
    if (call || emergency) {
      if (!mounted) return;
      setState(() {
        _emergencyPending = true;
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
            ? 'Opening your phone dialer with 999. Press Call to reach Bangladesh emergency services.'
            : nearNumber
            ? 'Did you mean to call 999? If you need emergency help, use the red Call 999 button below, then press Call in the phone app.'
            : 'Your symptoms could be urgent. If you are seriously ill, have trouble breathing, chest pain, or feel unsafe, seek emergency help now. Call 999 in Bangladesh. Do not wait for an AI response.',
        actions: const {'emergency_call': true},
      );
      if (call) await _dialEmergency();
      return;
    }
    if (_busy || _actionBusy || (text.trim().isEmpty && attachment == null))
      return;
    VoiceService.instance.stop();
    final message = ChatMessage.user(
      text: displayText ?? text,
      attachmentPath: attachment?.path,
      isImage: attachment != null,
      sessionId: _sessionId,
    );
    setState(() {
      _busy = true;
      _emergencyPending = false;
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
      if (!mounted) return;
      setState(() {
        _sessionId = reply.sessionId;
        _messages.add(reply);
        if (reply.actions['emergency_call'] == true) _emergencyPending = true;
      });
      _maybeRead(reply);
      if (reply.actions['open_booking'] == true) await _confirmBooking(reply);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.remove(message);
        _error = e is AIChatException ? e.message : 'Could not reach the AI assistant. Check your connection and backend.';
        _failedText = text;
        _failedLabel = displayText;
        _failedAttachment = attachment;
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scrollToBottom();
      }
    }
  }

  void _appendLocal(String text, {Map<String, dynamic> actions = const {}}) {
    if (!mounted) return;
    final reply = ChatMessage(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      sender: MessageSender.assistant,
      text: text,
      actions: actions,
      timestamp: DateTime.now(),
      sessionId: _sessionId,
    );
    setState(() => _messages.add(reply));
    _maybeRead(reply);
    _scrollToBottom();
  }

  Future<void> _confirmBooking(ChatMessage message) async {
    final doctorId = message.actions['selected_doctor'];
    final slotId = message.actions['selected_slot'];
    if (doctorId is! int || slotId is! int) return;
    try {
      final doctors = await DoctorApiService.getDoctors();
      final matches = doctors
          .where((d) => d.id == doctorId && d.isActive)
          .toList();
      final slots = await DoctorSlotService.getAvailableSlots(doctorId);
      final available = slots.where((s) => s.id == slotId).toList();
      if (!mounted) return;
      if (matches.length != 1 || available.length != 1) {
        _appendLocal(
          'This doctor or schedule is no longer available. Ask to change schedule.',
        );
        return;
      }
      final receipt = await showAppointmentConfirmationDialog(
        context: context,
        doctor: matches.single,
        slot: available.single,
      );
      if (!mounted) return;
      if (receipt == null) {
        _appendLocal(
          'Booking not confirmed. Type book appointment to review again, or change schedule.',
        );
        return;
      }
      _appendLocal(
        'Appointment submitted\n\nAppointment ID: #${receipt.appointmentId}\nDoctor: ${receipt.doctorName}\nSpecialty: ${receipt.specialty}\nHospital: ${receipt.hospital}\nDate: ${receipt.appointmentDate}\nTime: ${receipt.time}\nFee: ৳${receipt.fee}\nBooking status: ${receipt.status}\nPayment status: ${receipt.paymentStatus}\n\nCareLink records payment choices; it does not collect money.',
      );
    } catch (_) {
      _appendLocal(
        'Could not confirm booking. Check My Appointments before trying again.',
      );
    }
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

  Widget _welcome() => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 16),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: heroGradient,
            borderRadius: BorderRadius.circular(28),
            boxShadow: elevatedShadow(1.3),
          ),
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .16),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: .3)),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 34,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Hi, I’m your CareLink assistant',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.2,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Ask about your health, share a prescription or report, or speak to the assistant.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .85),
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .65),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, size: 18, color: muted),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'AI guidance is not a diagnosis. Messages and images are processed by Gemini — remove personal identifiers where possible and verify prescriptions with a pharmacist. In an emergency call 999.',
                  style: TextStyle(color: muted, fontSize: 12, height: 1.45),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white.withValues(alpha: 0.86),
        foregroundColor: navy,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: const Row(
          children: [
            BotAvatar(size: 32),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Assistant',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                    color: navy,
                  ),
                ),
                Text(
                  'Doctors • Labs • Medicines',
                  style: TextStyle(
                    fontSize: 11,
                    color: muted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ],
        ),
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
                      itemCount:
                          _messages.length +
                          (_messages.isEmpty ? 1 : 0) +
                          (_busy ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (_messages.isEmpty && index == 0) return _welcome();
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
                            ChatBubble(message: msg),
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
                                onSay: (text) => _send(text, null),
                                onSelection: (command, label) =>
                                    _send(command, null, displayText: label),
                                onBusy: (value) {
                                  if (mounted)
                                    setState(() => _actionBusy = value);
                                },
                                onResult: (text) {
                                  if (!mounted || _sessionId != msg.sessionId)
                                    return;
                                  _appendLocal(text);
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
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB42318),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: _dialEmergency,
                              icon: const Icon(Icons.phone_in_talk_rounded),
                              label: const Text('Call 999 • Emergency'),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Dismiss emergency option',
                            onPressed: () =>
                                setState(() => _emergencyPending = false),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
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
