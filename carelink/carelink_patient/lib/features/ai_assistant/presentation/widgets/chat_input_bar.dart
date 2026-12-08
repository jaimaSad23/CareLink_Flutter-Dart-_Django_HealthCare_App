import 'dart:io';

import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/voice_service.dart';

class ChatInputBar extends StatefulWidget {
  final Function(String text, File? attachment) onSendMessage;
  final bool isBusy;

  const ChatInputBar({
    super.key,
    required this.onSendMessage,
    this.isBusy = false,
  });

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _controller = TextEditingController();
  final ImagePicker _picker = ImagePicker();
  final VoiceService _voice = VoiceService.instance;
  File? _selectedImage;
  bool _bangla = false;
  String _beforeDictation = '';

  Future<void> _toggleMic() async {
    if (widget.isBusy) return;
    if (_voice.listening.value) {
      await _voice.stopListening();
      return;
    }
    _beforeDictation = _controller.text.trim();
    final started = await _voice.startListening(
      bangla: _bangla,
      onText: (words) {
        if (!mounted) return;
        final text = _beforeDictation.isEmpty ? words : '$_beforeDictation $words';
        _controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        setState(() {});
      },
    );
    if (!started && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Voice input is not available. Allow microphone access for CareLink, or type your message.',
          ),
        ),
      );
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 2400,
        maxHeight: 2400,
      );
      if (pickedFile != null && mounted) {
        setState(() {
          _selectedImage = File(pickedFile.path);
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not attach image: $e')));
      }
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Attach Image to Chat',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: navy,
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  'Do not share private images on a shared installation. Images are processed by Gemini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: muted, fontSize: 12),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: mint,
                  child: Icon(Icons.camera_alt, color: green),
                ),
                title: const Text('Take a Photo'),
                subtitle: const Text(
                  'Capture a clear photo of a prescription or report',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: mint,
                  child: Icon(Icons.photo_library, color: green),
                ),
                title: const Text('Upload from Gallery'),
                subtitle: const Text(
                  'Choose JPG or PNG image from your device',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleSend() {
    final text = _controller.text.trim();
    if (text.isEmpty && _selectedImage == null) return;
    if (widget.isBusy) return;
    if (_voice.listening.value) _voice.stopListening();

    widget.onSendMessage(
      text.isEmpty ? "Please analyze this uploaded medical image." : text,
      _selectedImage,
    );

    _controller.clear();
    setState(() {
      _selectedImage = null;
    });
  }

  @override
  void dispose() {
    if (_voice.listening.value) _voice.stopListening();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: .88),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A5C49).withValues(alpha: .10),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_selectedImage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: green.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      _selectedImage!,
                      width: 44,
                      height: 44,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Medical image attached',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: green,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Sending shares this image with Gemini for analysis.',
                          style: TextStyle(fontSize: 11, color: muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove image',
                    icon: const Icon(Icons.close_rounded, size: 18, color: muted),
                    onPressed: () => setState(() => _selectedImage = null),
                  ),
                ],
              ),
            ),
          ValueListenableBuilder<bool>(
            valueListenable: _voice.listening,
            builder: (context, listening, _) => AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: listening
                  ? Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          const _ListeningWave(),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _bangla ? 'শুনছি… কথা বলুন' : 'Listening… speak now',
                              style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: _toggleMic,
                            child: const Text('Done'),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _RoundIcon(
                icon: Icons.add_photo_alternate_outlined,
                tooltip: 'Attach an image',
                onTap: widget.isBusy ? null : _showAttachmentOptions,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.only(left: 16, right: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3FAF7),
                    borderRadius: BorderRadius.circular(26),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          minLines: 1,
                          maxLines: 5,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _handleSend(),
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(fontSize: 14.5, color: navy),
                          decoration: const InputDecoration(
                            hintText: 'Ask, or try “dr Rahman”, “CBC”, “Napa”…',
                            hintStyle: TextStyle(fontSize: 13, color: muted),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(vertical: 13),
                          ),
                        ),
                      ),
                      Tooltip(
                        message: 'Voice language: ${_bangla ? 'Bangla' : 'English'}',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => setState(() => _bangla = !_bangla),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
                            child: Text(
                              _bangla ? 'বাং' : 'EN',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                      ),
                      ValueListenableBuilder<bool>(
                        valueListenable: _voice.listening,
                        builder: (context, listening, _) => IconButton(
                          tooltip: listening ? 'Stop voice input' : 'Speak your message',
                          onPressed: widget.isBusy ? null : _toggleMic,
                          icon: Icon(
                            listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                            color: listening ? danger : green,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(
                enabled: !widget.isBusy &&
                    (_controller.text.trim().isNotEmpty || _selectedImage != null),
                busy: widget.isBusy,
                onTap: _handleSend,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.tooltip, this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Material(
      color: mint,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(icon, color: onTap == null ? muted : green, size: 23),
        ),
      ),
    ),
  );
}

class _SendButton extends StatelessWidget {
  const _SendButton({required this.enabled, required this.busy, required this.onTap});
  final bool enabled, busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 200),
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      gradient: enabled ? brandGradient : null,
      color: enabled ? null : const Color(0xFFB9D3CA),
      shape: BoxShape.circle,
      boxShadow: enabled
          ? [
              BoxShadow(
                color: green.withValues(alpha: .35),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
          : null,
    ),
    child: Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: enabled ? onTap : null,
        child: Center(
          child: busy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.arrow_upward_rounded, color: Colors.white, size: 22),
        ),
      ),
    ),
  );
}

/// Bars that move with the microphone level while dictating.
class _ListeningWave extends StatelessWidget {
  const _ListeningWave();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double>(
    valueListenable: VoiceService.instance.soundLevel,
    builder: (context, level, _) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final factor in const [.5, .8, 1.0, .7, .45])
          AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            width: 4,
            height: 6 + 18 * (level * factor).clamp(.08, 1.0),
            decoration: BoxDecoration(
              color: green,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}
