import 'package:flutter/foundation.dart';

import '../../../core/network/auth_session.dart';
import '../domain/chat_message.dart';

/// The open conversation, kept for as long as the app runs.
///
/// The AI tab is rebuilt whenever the patient switches tabs; keeping the chat
/// here means they come back to the same conversation (and a reply that
/// arrives while they are on another tab is not lost). It starts empty after
/// an app restart, a logout or a profile switch.
abstract final class AIChatStore {
  static final List<ChatMessage> messages = [];
  static String? sessionId;

  /// True while a reply is on its way (shows the "thinking" bubble).
  static bool busy = false;

  /// Bumped on every change so an open AI page can redraw.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static int _generation = AuthSession.generation;

  /// Forget the conversation if another account or profile is now active.
  static void ensureAccount() {
    if (_generation == AuthSession.generation) return;
    _generation = AuthSession.generation;
    reset();
  }

  static void reset() {
    messages.clear();
    sessionId = null;
    busy = false;
    changed();
  }

  static void changed() => revision.value++;
}
