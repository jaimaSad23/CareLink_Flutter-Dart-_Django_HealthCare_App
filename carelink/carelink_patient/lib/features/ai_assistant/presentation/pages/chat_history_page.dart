import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../data/ai_chat_service.dart';
import '../../domain/chat_message.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/network/session_http.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class ChatHistoryPage extends StatefulWidget {
  const ChatHistoryPage({super.key, this.activeSessionId});
  final String? activeSessionId;

  @override
  State<ChatHistoryPage> createState() => _ChatHistoryPageState();
}

class _ChatHistoryPageState extends State<ChatHistoryPage> {
  late Future<List<ChatSessionSummary>> _sessions;
  bool _deleting = false;
  bool _activeDeleted = false;

  @override
  void initState() {
    super.initState();
    _sessions = AIChatService.fetchSessions();
  }

  void _reload() => setState(() => _sessions = AIChatService.fetchSessions());

  Future<void> _delete(ChatSessionSummary session) async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete chat?'),
        content: const Text(
          'This conversation and its messages will be removed. Uploaded medical documents remain in your health records or prescriptions until you delete them there.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: danger)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _deleting = true);
    try {
      await AIChatService.deleteSession(session.id);
      if (!mounted) return;
      if (session.id == widget.activeSessionId) _activeDeleted = true;
      _reload();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AIChatException ? e.message : 'Could not delete chat.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<String>(
    canPop: !_activeDeleted && !_deleting,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop && _activeDeleted && !_deleting) {
        Navigator.of(context).pop('');
      }
    },
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        scrolledUnderElevation: 0,
        title: const Text(
          'Chat History',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _deleting
              ? null
              : () => Navigator.pop(context, _activeDeleted ? '' : null),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: FutureBuilder<List<ChatSessionSummary>>(
              future: _sessions,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const CareLinkSkeleton();
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            'Could not load chat history.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: muted),
                          ),
                          TextButton(
                            onPressed: _reload,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final sessions = snapshot.data ?? [];
                if (sessions.isEmpty) {
                  return const Center(
                    child: Text(
                      'No previous conversations.',
                      style: TextStyle(color: muted),
                    ),
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    SessionHttp.invalidate();
                    _reload();
                    try {
                      await _sessions;
                    } catch (_) {}
                  },
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    itemCount: sessions.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final session = sessions[index];
                      return Card(
                        elevation: 0,
                        margin: EdgeInsets.zero,
                        color: const Color(0xE5EAF9F1),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: const BorderSide(color: cardBorder),
                        ),
                        child: ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: mint,
                            child: Icon(
                              Icons.chat_bubble_outline,
                              color: green,
                            ),
                          ),
                          title: Text(
                            session.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: navy,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            '${MaterialLocalizations.of(context).formatShortDate(session.updatedAt.toLocal())} · ${session.messageCount} messages\n${session.lastMessage}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted),
                          ),
                          trailing: IconButton(
                            tooltip: 'Delete chat',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: muted,
                            ),
                            onPressed: _deleting
                                ? null
                                : () => _delete(session),
                          ),
                          onTap: _deleting
                              ? null
                              : () => Navigator.pop(context, session.id),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
