import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../data/ai_chat_service.dart';
import '../../domain/chat_message.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_input_bar.dart';
import '../widgets/quick_suggestion_chips.dart';
import 'chat_history_page.dart';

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
    if (_busy) return;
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
    if (_busy || (text.trim().isEmpty && attachment == null)) return;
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

  Future<void> _openHistory() async {
    if (_busy) return;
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
          decoration: const BoxDecoration(color: mint, shape: BoxShape.circle),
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
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: const Text(
            'AI guidance is not a diagnosis. You can ask it to analyze symptoms, prescriptions, and test reports, suggest doctors, show schedules, and help with lab/medicine cart actions. Verify important medical decisions with a clinician or pharmacist. In an emergency, seek urgent care.',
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
        backgroundColor: pageBackground,
        foregroundColor: navy,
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
            onPressed: _busy ? null : _openHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'New chat',
            onPressed: _busy ? null : _newChat,
            icon: const Icon(Icons.add_comment_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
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
                      return ChatBubble(message: _messages[index]);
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
                if (_messages.isEmpty &&
                    !_busy &&
                    MediaQuery.viewInsetsOf(context).bottom == 0)
                  QuickSuggestionChips(
                    onSelectSuggestion: (text) => _send(text, null),
                  ),
                ChatInputBar(
                  key: ValueKey(_composerVersion),
                  isBusy: _busy,
                  onSendMessage: _send,
                ),
              ],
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
