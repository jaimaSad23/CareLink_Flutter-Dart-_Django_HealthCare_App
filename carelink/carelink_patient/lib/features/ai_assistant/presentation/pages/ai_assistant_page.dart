import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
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
  File? _failedAttachment;
  int _composerVersion = 0;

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
    _scrollController.dispose();
    super.dispose();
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
    setState(() {
      _messages.clear();
      _sessionId = null;
      _error = null;
      _failedText = null;
      _failedAttachment = null;
      _composerVersion++;
    });
  }

  Future<void> _send(String text, File? attachment) async {
    if (_busy || _actionBusy || (text.trim().isEmpty && attachment == null)) return;
    final message = ChatMessage.user(
      text: text,
      attachmentPath: attachment?.path,
      isImage: attachment != null,
      sessionId: _sessionId,
    );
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
      if (!mounted) return;
      setState(() {
        _sessionId = reply.sessionId;
        _messages.add(reply);
      });
      if (reply.actions['open_booking'] == true) await _confirmBooking(reply);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.remove(message);
        _error = e is AIChatException ? e.message : 'Could not reach the AI assistant. Check your connection and backend.';
        _failedText = text;
        _failedAttachment = attachment;
      });
    } finally {
      if (mounted) {
        setState(() => _busy = false);
        _scrollToBottom();
      }
    }
  }

  void _appendLocal(String text) {
    if (!mounted) return;
    setState(() => _messages.add(ChatMessage(id: 'local-${DateTime.now().microsecondsSinceEpoch}', sender: MessageSender.assistant,
      text: text, timestamp: DateTime.now(), sessionId: _sessionId)));
    _scrollToBottom();
  }

  Future<void> _confirmBooking(ChatMessage message) async {
    final doctorId = message.actions['selected_doctor'];
    final slotId = message.actions['selected_slot'];
    if (doctorId is! int || slotId is! int) return;
    try {
      final doctors = await DoctorApiService.getDoctors();
      final matches = doctors.where((d) => d.id == doctorId && d.isActive).toList();
      final slots = await DoctorSlotService.getAvailableSlots(doctorId);
      final available = slots.where((s) => s.id == slotId).toList();
      if (!mounted) return;
      if (matches.length != 1 || available.length != 1) {
        _appendLocal('This doctor or schedule is no longer available. Ask to change schedule.');
        return;
      }
      final receipt = await showAppointmentConfirmationDialog(context: context, doctor: matches.single, slot: available.single);
      if (!mounted) return;
      if (receipt == null) {
        _appendLocal('Booking not confirmed. Type book appointment to review again, or change schedule.');
        return;
      }
      _appendLocal('Appointment submitted\n\nAppointment ID: #${receipt.appointmentId}\nDoctor: ${receipt.doctorName}\nSpecialty: ${receipt.specialty}\nHospital: ${receipt.hospital}\nDate: ${receipt.appointmentDate}\nTime: ${receipt.time}\nFee: ৳${receipt.fee}\nBooking status: ${receipt.status}\nPayment status: ${receipt.paymentStatus}\n\nCareLink records payment choices; it does not collect money.');
    } catch (_) {
      _appendLocal('Could not confirm booking. Check My Appointments before trying again.');
    }
  }

  Future<void> _openHistory() async {
    if (_busy || _actionBusy) return;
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
    padding: const EdgeInsets.only(top: 32, bottom: 16),
    child: Column(
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: glassMint.withValues(alpha: 0.9), shape: BoxShape.circle),
          child: const Icon(Icons.smart_toy_outlined, color: green, size: 42),
        ),
        const SizedBox(height: 16),
        const Text(
          'How can I help you?',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: navy,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Ask about symptoms, analyze a prescription or report, find top doctors, or get lab and medicine help.',
          textAlign: TextAlign.center,
          style: TextStyle(color: muted, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: mintSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: const Text(
            'AI guidance is not a diagnosis. Images and messages are processed by Gemini. Remove personal identifiers where possible and verify extracted prescriptions with a pharmacist. In an emergency, seek urgent care.',
            style: TextStyle(color: muted, fontSize: 12, height: 1.5),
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
        backgroundColor: glassMint.withValues(alpha: 0.92),
        foregroundColor: deepMint,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        title: const Text(
          'AI Assistant',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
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
                      final latestServer = _messages.lastIndexWhere((m) => m.sender == MessageSender.assistant && !m.id.startsWith('local-'));
                      return Column(
                        key: ValueKey(msg.id),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ChatBubble(message: msg),
                          if (msg.sender == MessageSender.assistant && (msg.actions.isNotEmpty || (msg.medicines?.isNotEmpty ?? false)))
                            ChatActionPanel(
                              key: ValueKey('actions-${msg.id}'),
                              message: msg,
                              enabled: !_busy && index == latestServer,
                              onSay: (text) => _send(text, null),
                              onBusy: (value) { if (mounted) setState(() => _actionBusy = value); },
                              onResult: (text) {
                                if (!mounted || _sessionId != msg.sessionId) return;
                                setState(() => _messages.add(ChatMessage(
                                  id: 'local-${DateTime.now().microsecondsSinceEpoch}',
                                  sender: MessageSender.assistant,
                                  text: text,
                                  timestamp: DateTime.now(),
                                  sessionId: _sessionId,
                                )));
                                _scrollToBottom();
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
                            style: const TextStyle(color: danger, fontSize: 12),
                          ),
                        ),
                        if (_failedText != null)
                          TextButton(
                            onPressed: _busy
                                ? null
                                : () => _send(_failedText!, _failedAttachment),
                            child: const Text('Retry'),
                          ),
                      ],
                    ),
                  ),
                ChatInputBar(
                  key: ValueKey(_composerVersion),
                  isBusy: _busy || _actionBusy,
                  onSendMessage: _send,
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
              child: PatientBottomNavigation(
                selectedTab: 'AI Assistant',
              ),
            ),
    );
  }
}
