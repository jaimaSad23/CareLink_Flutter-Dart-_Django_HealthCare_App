import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/theme/medication_feature_theme.dart';
import '../../../upload_prescription/presentation/pages/upload_prescription_page.dart';

import 'package:image_picker/image_picker.dart';

import '../../../../core/theme/carelink_colors.dart';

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
  File? _selectedImage;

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
                  child: Icon(Icons.description_outlined, color: green),
                ),
                title: const Text('Upload Prescription'),
                subtitle: const Text(
                  'Review and save medicines to Your Medication',
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.of(context, rootNavigator: true).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const MedicationFeatureTheme(
                        child: UploadPrescriptionPage(),
                      ),
                    ),
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: mint,
                  child: Icon(Icons.camera_alt, color: green),
                ),
                title: const Text('Take a Photo'),
                subtitle: const Text(
                  'Capture clear photo of your prescription',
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

    widget.onSendMessage(
      text.isEmpty ? "Please analyze my uploaded prescription." : text,
      _selectedImage,
    );

    _controller.clear();
    setState(() {
      _selectedImage = null;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: MediaQuery.of(context).padding.bottom + 8,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: cardBorder.withValues(alpha: 0.8), width: 1),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, -2),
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
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: green.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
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
                          'Prescription Image Attached',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
                    icon: const Icon(Icons.close, size: 18, color: muted),
                    onPressed: () {
                      setState(() {
                        _selectedImage = null;
                      });
                    },
                  ),
                ],
              ),
            ),
          Row(
            children: [
              // Attachment button (teal)
              IconButton(
                icon: const Icon(
                  Icons.attach_file_rounded,
                  color: green,
                  size: 24,
                ),
                tooltip: 'Upload your prescription',
                onPressed: widget.isBusy ? null : _showAttachmentOptions,
              ),

              // Pill Search-Style Text Field matching reference image
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7FAF9),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: cardBorder),
                  ),
                  child: TextField(
                    controller: _controller,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _handleSend(),
                    style: const TextStyle(fontSize: 14, color: navy),
                    decoration: const InputDecoration(
                      hintText: 'Type your message or symptoms...',
                      hintStyle: TextStyle(fontSize: 13, color: muted),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(vertical: 11),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // Send action button
              InkWell(
                onTap: widget.isBusy ? null : _handleSend,
                borderRadius: BorderRadius.circular(24),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: widget.isBusy ? muted : green,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: green.withValues(alpha: 0.35),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
