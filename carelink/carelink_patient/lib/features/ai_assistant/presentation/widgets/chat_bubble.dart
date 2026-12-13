import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/voice_service.dart';
import '../../domain/chat_message.dart';

class ChatBubble extends StatelessWidget {
  final ChatMessage message;

  const ChatBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    if (message.isThinking) return const _ThinkingBubble();

    final isUser = message.sender == MessageSender.user;
    final maxWidth = MediaQuery.sizeOf(context).width * (isUser ? .76 : .82);

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: maxWidth.clamp(160, 640).toDouble(),
      ),
      padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
      decoration: BoxDecoration(
        gradient: isUser ? brandGradient : null,
        color: isUser ? null : const Color(0xE8EAF9F2),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(20),
          topRight: const Radius.circular(20),
          bottomLeft: Radius.circular(isUser ? 20 : 6),
          bottomRight: Radius.circular(isUser ? 6 : 20),
        ),
        border: isUser ? null : Border.all(color: Colors.white),
        boxShadow: [
          BoxShadow(
            color: (isUser ? green : const Color(0xFF0A5C49)).withValues(
              alpha: isUser ? .22 : .08,
            ),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (message.attachmentPath != null) ...[
            _AttachmentPreview(path: message.attachmentPath!),
            const SizedBox(height: 8),
          ],
          if (message.hasAttachment && message.attachmentPath == null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.image_outlined,
                    size: 15,
                    color: isUser ? Colors.white70 : muted,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Image submitted',
                    style: TextStyle(
                      color: isUser ? Colors.white70 : muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          if (message.text.isNotEmpty)
            SelectableText(
              message.text.replaceAll('**', ''),
              style: TextStyle(
                fontSize: 14.5,
                height: 1.48,
                color: isUser ? Colors.white : navy,
                fontWeight: isUser ? FontWeight.w500 : FontWeight.w400,
              ),
            ),
          if (message.doctorRecommendation != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: green.withValues(alpha: 0.25)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.medical_services_rounded,
                    size: 15,
                    color: green,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Recommended: ${message.doctorRecommendation}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: green,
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

    final meta = Padding(
      padding: const EdgeInsets.only(top: 4, left: 4, right: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            TimeOfDay.fromDateTime(message.timestamp.toLocal()).format(context),
            style: const TextStyle(fontSize: 10.5, color: muted),
          ),
          if (!isUser && message.text.trim().isNotEmpty) ...[
            const SizedBox(width: 6),
            _SpeakButton(id: message.id, text: message.text),
            _CopyButton(text: message.text),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[const BotAvatar(), const SizedBox(width: 8)],
          Flexible(
            child: Column(
              crossAxisAlignment: isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [bubble, meta],
            ),
          ),
          if (isUser) ...[const SizedBox(width: 8), const _UserAvatar()],
        ],
      ),
    );
  }
}

/// Assistant avatar with the brand gradient.
class BotAvatar extends StatelessWidget {
  const BotAvatar({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      gradient: brandGradient,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: [
        BoxShadow(
          color: green.withValues(alpha: .3),
          blurRadius: 8,
          offset: const Offset(0, 3),
        ),
      ],
    ),
    child: Icon(
      Icons.auto_awesome_rounded,
      color: Colors.white,
      size: size * .5,
    ),
  );
}

class _UserAvatar extends StatelessWidget {
  const _UserAvatar();

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
      shape: BoxShape.circle,
      border: Border.all(color: cardBorder),
    ),
    child: const Icon(Icons.person_rounded, color: green, size: 18),
  );
}

/// Read-aloud control for one assistant message.
class _SpeakButton extends StatelessWidget {
  const _SpeakButton({required this.id, required this.text});
  final String id, text;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: VoiceService.instance.speakingId,
    builder: (context, speaking, _) {
      final active = speaking == id;
      return Tooltip(
        message: active ? 'Stop reading' : 'Read aloud',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => VoiceService.instance.toggleSpeak(id, text),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: active ? green : Colors.white.withValues(alpha: .7),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  active ? Icons.stop_rounded : Icons.volume_up_rounded,
                  size: 15,
                  color: active ? Colors.white : green,
                ),
                const SizedBox(width: 4),
                Text(
                  active ? 'Stop' : 'Listen',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: active ? Colors.white : green,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _CopyButton extends StatelessWidget {
  const _CopyButton({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Copy',
    visualDensity: VisualDensity.compact,
    iconSize: 15,
    color: muted,
    onPressed: () {
      Clipboard.setData(ClipboardData(text: text));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copied'), duration: Duration(seconds: 1)),
      );
    },
    icon: const Icon(Icons.copy_rounded),
  );
}

class _AttachmentPreview extends StatelessWidget {
  const _AttachmentPreview({required this.path});
  final String path;

  @override
  Widget build(BuildContext context) {
    final file = File(path);
    final exists = file.existsSync();
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 190, maxWidth: 240),
        color: Colors.white.withValues(alpha: .25),
        child: exists
            ? Image.file(file, fit: BoxFit.contain)
            : const Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.description_rounded, color: Colors.white),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Prescription attached',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// Animated "typing" indicator.
class _ThinkingBubble extends StatefulWidget {
  const _ThinkingBubble();

  @override
  State<_ThinkingBubble> createState() => _ThinkingBubbleState();
}

class _ThinkingBubbleState extends State<_ThinkingBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        const BotAvatar(),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
              bottomRight: Radius.circular(20),
              bottomLeft: Radius.circular(6),
            ),
            boxShadow: elevatedShadow(.6),
          ),
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  Transform.translate(
                    offset: Offset(
                      0,
                      -4 *
                          (1 -
                                  ((((_c.value * 3) - i) % 3) - .5).abs().clamp(
                                        0,
                                        1,
                                      ) *
                                      2)
                              .clamp(0, 1)
                              .toDouble(),
                    ),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: green.withValues(alpha: .55 + .15 * i),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                const Text(
                  'CareLink AI is thinking…',
                  style: TextStyle(
                    fontSize: 12,
                    color: muted,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
