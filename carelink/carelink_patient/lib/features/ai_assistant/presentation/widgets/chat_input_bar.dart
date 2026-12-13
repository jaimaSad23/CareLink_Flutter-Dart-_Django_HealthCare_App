import 'dart:io';

import 'package:flutter/material.dart';

import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/voice/voice_service.dart';
import '../../../../core/voice/emergency_support.dart';

class ChatInputBar extends StatefulWidget {
  final Function(String text, File? attachment) onSendMessage;
  final bool isBusy;
  final ValueChanged<String>? onPossibleEmergency;

  const ChatInputBar({
    super.key,
    required this.onSendMessage,
    this.isBusy = false,
    this.onPossibleEmergency,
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
  bool _startingMic = false;
  int _dictationEpoch = 0;
  bool _dictated = false;
  bool _awaitingFinal = false;

  // Speech recognition often spells out numbers. Preserve all other text,
  // and use the exact command grammar already supported by CareLink.
  String _voiceCommand(String text) {
    final match = RegExp(
      r'^(?:(?:choose|select|book)\s+)?(doctor|slot|schedule)\s+(one|two|three|four|five|six|seven|eight|nine|ten|eleven|twelve)\s*[.!?]?$',
      caseSensitive: false,
    ).firstMatch(text.trim());
    if (match == null) return text;
    const numbers = [
      'one',
      'two',
      'three',
      'four',
      'five',
      'six',
      'seven',
      'eight',
      'nine',
      'ten',
      'eleven',
      'twelve',
    ];
    final number = numbers.indexOf(match.group(2)!.toLowerCase()) + 1;
    return '${match.group(1)!.toLowerCase()} $number';
  }

  bool get _dictating =>
      _voice.listening.value || _awaitingFinal || _startingMic;

  /// The patient started typing (or tapped the box) while dictating: stop the
  /// microphone, keep every word already heard and hand the text to the
  /// keyboard. Nothing is sent and nothing typed is overwritten.
  void _switchToTyping() {
    if (!_dictating) return;
    ++_dictationEpoch; // late recognition results are ignored from now on
    _voice.cancelListening();
    setState(() {
      _startingMic = false;
      _awaitingFinal = false;
      _dictated = false;
    });
  }

  Future<void> _toggleMic() async {
    if (widget.isBusy || _startingMic) return;
    if (_voice.listening.value) {
      await _voice.stopListening();
      return;
    }
    if (_awaitingFinal) return;
    // Switching from typing to voice: close the keyboard and continue after
    // whatever is already typed (it is kept, never replaced).
    FocusScope.of(context).unfocus();
    _beforeDictation = _controller.text.trim();
    final epoch = ++_dictationEpoch;
    setState(() {
      _startingMic = true;
      _awaitingFinal = true;
    });
    final started = await _voice.startListening(
      bangla: _bangla,
      onText: (words) {
        if (!mounted || epoch != _dictationEpoch || widget.isBusy) return;
        if (words.trim().isEmpty) return;
        final text = _beforeDictation.isEmpty
            ? words
            : '$_beforeDictation $words';
        _controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        setState(() => _dictated = true);
      },
      onFinal: (words, alternateEmergency) {
        if (!mounted || epoch != _dictationEpoch) return;
        setState(() {
          _startingMic = false;
          _awaitingFinal = false;
        });
        if (words.trim().isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'I didn’t hear anything. Tap Speak and talk near the phone. You can pause; I keep listening until you stop for a few seconds.',
              ),
            ),
          );
          return;
        }
        // Emergency detection is local and stays available even if a
        // previous request is still being processed.
        if (widget.isBusy &&
            !alternateEmergency &&
            !EmergencySupport.mayBeEmergency(words))
          return;
        final text = _beforeDictation.isEmpty
            ? words
            : '$_beforeDictation $words';
        _controller.text = text;
        _dictated = true;
        // Do not upload a medical image without an explicit Send tap.
        // An emergency command must remain usable with an image attached.
        if (EmergencySupport.mayBeEmergency(words) || alternateEmergency) {
          ++_dictationEpoch;
          if (!EmergencySupport.mayBeEmergency(words) &&
              alternateEmergency &&
              widget.onPossibleEmergency != null) {
            widget.onPossibleEmergency!(words);
          } else {
            widget.onSendMessage(words, null);
          }
          _controller.clear();
          setState(() => _dictated = false);
          return;
        }
        if (_selectedImage != null) return;
        _handleSend();
      },
    );
    if (!mounted || epoch != _dictationEpoch) {
      return;
    }
    setState(() => _startingMic = false);
    if (!started) {
      setState(() => _awaitingFinal = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Voice input is not available. Allow microphone access and enable a speech recognition service, or type your message.',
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
                  'Images you send are processed by Gemini and saved privately in your active profile. Delete them in My Prescriptions or Health Records.',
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
    if (_startingMic) return;
    final raw = _controller.text.trim();
    final text = _dictated ? _voiceCommand(raw) : raw;
    if (text.isEmpty && _selectedImage == null) return;
    if (widget.isBusy) return;
    ++_dictationEpoch;
    final wasDictating = _awaitingFinal || _voice.listening.value;
    _awaitingFinal = false;
    if (wasDictating) _voice.cancelListening();

    widget.onSendMessage(
      text.isEmpty ? "Please analyze this uploaded medical image." : text,
      _selectedImage,
    );

    _controller.clear();
    setState(() {
      _selectedImage = null;
      _dictated = false;
    });
  }

  @override
  void dispose() {
    ++_dictationEpoch;
    _voice.cancelListening();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 4, 8, 6),
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 10,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xEEFFFFFF), width: 1.5),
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
                      fit: BoxFit.contain,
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
                    icon: const Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: muted,
                    ),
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
                              _bangla
                                  ? 'শুনছি… থেমে ভাবতে পারেন, আমি শুনতে থাকব'
                                  : 'Listening… you can pause, I keep listening',
                              style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              ++_dictationEpoch;
                              _voice.cancelListening();
                              _controller.text = _beforeDictation;
                              setState(() {
                                _awaitingFinal = false;
                                _startingMic = false;
                                _dictated = false;
                              });
                            },
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: _voice.listening,
                  builder: (context, listening, _) => FilledButton.icon(
                    onPressed:
                        widget.isBusy ||
                            _startingMic ||
                            (_awaitingFinal && !listening)
                        ? null
                        : _toggleMic,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      minimumSize: const Size(0, 42),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      listening ? Icons.stop_rounded : Icons.mic_rounded,
                    ),
                    label: Text(
                      _startingMic
                          ? 'Starting…'
                          : listening
                          ? 'Send voice'
                          : _awaitingFinal
                          ? 'Processing…'
                          : 'Speak',
                    ),
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: _voice.autoRead,
                  builder: (context, on, _) => FilterChip(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    avatar: Icon(
                      on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                      size: 16,
                    ),
                    label: Text(on ? 'Replies on' : 'Replies off'),
                    selected: on,
                    onSelected: (value) {
                      _voice.autoRead.value = value;
                      if (!value) _voice.stop();
                    },
                  ),
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: _voice.listening,
                  builder: (context, listening, _) => TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(40, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                    onPressed:
                        listening ||
                            _startingMic ||
                            _awaitingFinal ||
                            widget.isBusy
                        ? null
                        : () => setState(() => _bangla = !_bangla),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_bangla ? 'বাংলা' : 'EN'),
                        const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_dictated &&
              !_awaitingFinal &&
              _controller.text.trim().isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text(
                'Tap Send to submit a draft or attached image.',
                style: TextStyle(fontSize: 11, color: muted),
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
                          onTap: _switchToTyping,
                          onChanged: (_) {
                            // Typing during dictation switches to typing.
                            _switchToTyping();
                            setState(() {});
                          },
                          style: const TextStyle(fontSize: 14.5, color: navy),
                          decoration: const InputDecoration(
                            hintText: 'Type a message…',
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
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _SendButton(
                enabled:
                    !widget.isBusy &&
                    !_startingMic &&
                    (_controller.text.trim().isNotEmpty ||
                        _selectedImage != null),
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
  const _SendButton({
    required this.enabled,
    required this.busy,
    required this.onTap,
  });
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
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(
                  Icons.arrow_upward_rounded,
                  color: Colors.white,
                  size: 22,
                ),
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
