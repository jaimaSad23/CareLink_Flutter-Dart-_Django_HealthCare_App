import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/auth_session.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/medical_document_viewer.dart';
import 'lab_heading.dart';
import 'lab_panel.dart';
import 'lab_error.dart';

class UploadedLabDocuments extends StatefulWidget {
  const UploadedLabDocuments({super.key});

  @override
  State<UploadedLabDocuments> createState() => _UploadedLabDocumentsState();
}

class _UploadedLabDocumentsState extends State<UploadedLabDocuments> {
  final _api = ApiClient();
  final _picker = ImagePicker();
  late Future<List<Map<String, dynamic>>> _rows;
  bool _busy = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final data = await _api.get(medicalDocumentPath) as Map<String, dynamic>;
    return (data['results'] as List).map((row) => Map<String, dynamic>.from(row as Map)).toList();
  }

  @override
  void initState() {
    super.initState();
    _rows = _load();
  }

  void _refresh() => setState(() => _rows = _load());

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    final epoch = AuthSession.generation;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && epoch == AuthSession.generation) _refresh();
    } catch (e) {
      if (mounted && epoch == AuthSession.generation) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e is ApiException ? e.message : 'Could not complete the document action.')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _upload() async {
    final epoch = AuthSession.generation;
    final source = await showModalBottomSheet<ImageSource>(context: context, builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Choose report photo'),
          onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
        ListTile(leading: const Icon(Icons.camera_alt_outlined), title: const Text('Take report photo'),
          onTap: () => Navigator.pop(ctx, ImageSource.camera)),
      ]),
    ));
    if (source == null || !mounted || epoch != AuthSession.generation) return;
    await _run(() async {
      final selected = await _picker.pickImage(source: source);
      if (selected == null || !mounted) return;
      AuthSession.check(epoch);
      if (await selected.length() > 8 * 1024 * 1024) throw ApiException('Choose an image no larger than 8 MB.');
      AuthSession.check(epoch);
      await _api.postFile(medicalDocumentPath, 'file', File(selected.path), timeout: const Duration(seconds: 60));
      if (mounted && epoch == AuthSession.generation) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lab report saved to Health Records.')));
    });
  }

  Future<void> _delete(int id) async {
    final epoch = AuthSession.generation;
    if (!await confirmMedicalDocumentDelete(context, 'uploaded document') || !mounted || epoch != AuthSession.generation) return;
    await _run(() async { await _api.delete('$medicalDocumentPath$id/'); });
  }

  Future<void> _classify(int id, String kind) async {
    await _run(() async {
      await _api.patchJson('$medicalDocumentPath$id/', {'kind': kind});
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(
        kind == 'prescription' ? 'Moved to My Prescriptions.' : 'Saved as a lab report.')));
    });
  }

  Widget _card(Map<String, dynamic> row) {
    final id = row['id'] as int;
    final unknown = row['kind'] == 'unclassified';
    final created = DateTime.tryParse('${row['created_at']}')?.toLocal();
    final date = created == null ? '' : '${MaterialLocalizations.of(context).formatMediumDate(created)} · ${TimeOfDay.fromDateTime(created).format(context)}';
    return Padding(padding: const EdgeInsets.only(top: 8), child: LabPanel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Icon(Icons.description_outlined, color: green),
        const SizedBox(width: 10),
        Expanded(child: Text(unknown ? 'Unclassified document' : 'Uploaded lab report',
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: navy))),
      ]),
      Text('Uploaded: $date', style: const TextStyle(color: muted)),
      if (unknown) const Text('Choose the document type if this is a prescription or lab report.'),
      Wrap(spacing: 8, runSpacing: 4, children: [
        OutlinedButton.icon(onPressed: _busy ? null : () => openMedicalDocument(context, id, unknown ? 'Medical document' : 'Lab report'),
            icon: const Icon(Icons.visibility_outlined), label: const Text('View original')),
        TextButton.icon(onPressed: _busy ? null : () => _delete(id),
            icon: const Icon(Icons.delete_outline, color: danger), label: const Text('Delete', style: TextStyle(color: danger))),
        if (unknown) ...[
          OutlinedButton(onPressed: _busy ? null : () => _classify(id, 'prescription'), child: const Text('Save as prescription')),
          OutlinedButton(onPressed: _busy ? null : () => _classify(id, 'lab_report'), child: const Text('Save as lab report')),
        ],
      ]),
    ])));
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    const LabHeading('Uploaded documents', Icons.folder_open_outlined),
    const Text('Your uploaded lab reports and images from AI Assistant.', style: TextStyle(color: muted)),
    Row(children: [
      Expanded(child: FilledButton.icon(onPressed: _busy ? null : _upload,
        icon: const Icon(Icons.upload_file_outlined), label: const Text('Upload lab report'))),
      IconButton(onPressed: _busy ? null : _refresh, icon: const Icon(Icons.refresh), tooltip: 'Refresh documents'),
    ]),
    if (_busy) const LinearProgressIndicator(),
    FutureBuilder<List<Map<String, dynamic>>>(future: _rows, builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snapshot.hasError) return LabError(message: 'Could not load uploaded documents.', retry: _refresh);
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return const LabPanel(child: Text('No uploaded reports yet.'));
      return Column(children: rows.map(_card).toList());
    }),
    const SizedBox(height: 16),
  ]);
}
