import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../network/api_config.dart';
import '../network/auth_session.dart';
import '../network/session_http.dart';
import '../theme/carelink_colors.dart';
import 'carelink_app_bar.dart';

const medicalDocumentPath = '/api/patient/profile/documents/';

Future<void> openMedicalDocument(BuildContext context, int id, String title) async {
  await Navigator.of(context).push<void>(MaterialPageRoute<void>(
    builder: (_) => _MedicalDocumentViewer(id: id, title: title),
  ));
}

Future<bool> confirmMedicalDocumentDelete(BuildContext context, String title,
    {bool prescription = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete $title?'),
        content: Text(prescription
            ? 'The uploaded prescription and its analysis will be removed. Your saved medicines and reminders will remain.'
            : 'This uploaded document will be permanently removed from your health records. Clinic-issued reports are not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete', style: TextStyle(color: danger))),
        ],
      ),
    ) ?? false;

class _MedicalDocumentViewer extends StatefulWidget {
  const _MedicalDocumentViewer({required this.id, required this.title});
  final int id;
  final String title;

  @override
  State<_MedicalDocumentViewer> createState() => _MedicalDocumentViewerState();
}

class _MedicalDocumentViewerState extends State<_MedicalDocumentViewer> {
  final int _epoch = AuthSession.generation;
  late Future<MemoryImage> _image;
  MemoryImage? _provider;

  @override
  void initState() {
    super.initState();
    _image = _load();
    AuthSession.changes.addListener(_sessionChanged);
  }

  void _sessionChanged() {
    if (AuthSession.generation != _epoch && mounted) {
      _provider?.evict();
      setState(() {});
    }
  }

  Future<MemoryImage> _load() async {
    AuthSession.check(_epoch);
    final response = await SessionHttp.shared.get(
      Uri.parse('${ApiConfig.baseUrl}$medicalDocumentPath${widget.id}/'),
      headers: const {'Accept': 'application/json'},
    ).timeout(const Duration(seconds: 45));
    AuthSession.check(_epoch);
    if (!mounted) throw StateError('Viewer closed.');
    if (response.statusCode != 200 ||
        !(response.headers['content-type'] ?? '').startsWith('image/')) {
      throw StateError(response.statusCode == 404
          ? 'This document is no longer available.' : 'Could not open the document.');
    }
    final provider = MemoryImage(Uint8List.fromList(response.bodyBytes));
    _provider = provider;
    return provider;
  }

  @override
  void dispose() {
    AuthSession.changes.removeListener(_sessionChanged);
    _provider?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(title: Text(widget.title), foregroundColor: navy,
        backgroundColor: Colors.transparent),
    body: SafeArea(child: AuthSession.generation != _epoch
      ? const Center(child: Text('Profile changed. Close this document.'))
      : FutureBuilder<MemoryImage>(
        future: _image,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Could not load this document.'),
              TextButton(onPressed: () => setState(() => _image = _load()), child: const Text('Retry')),
            ]));
          }
          return Column(children: [
            const Padding(padding: EdgeInsets.all(12), child: Text('Pinch to zoom · Original uploaded image', style: TextStyle(color: muted))),
            Expanded(child: InteractiveViewer(minScale: 1, maxScale: 5,
                child: Center(child: Image(image: snapshot.data!, fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Text('This image could not be displayed.'))))),
          ]);
        },
      )),
  );
}
