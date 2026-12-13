import 'package:flutter/material.dart';

import '../../data/admin_api_service.dart';

List<Map<String, dynamic>> _maps(dynamic data) =>
    (data as List? ?? const []).map((x) => Map<String, dynamic>.from(x as Map)).toList();

/// Shared server-defined forms. All writes use the authenticated admin API.
class AdminManagementTab extends StatefulWidget {
  const AdminManagementTab({super.key, required this.api, this.onChanged, this.initialResource});
  final AdminApiService api;
  final VoidCallback? onChanged;
  final String? initialResource;

  @override
  State<AdminManagementTab> createState() => _AdminManagementTabState();
}

class _AdminManagementTabState extends State<AdminManagementTab> {
  late Future<Map<String, dynamic>> _index = widget.api.managementIndex();
  Future<Map<String, dynamic>>? _rows;
  String? _key;
  int _page = 1;
  bool _busy = false;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _key = widget.initialResource;
    if (_key != null) _rows = widget.api.managementList(_key!, '', 1);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() {
    final key = _key;
    if (key == null) return;
    setState(() => _rows = widget.api.managementList(key, _search.text.trim(), _page));
  }

  void _select(String? key) {
    if (key == null) return;
    setState(() {
      _key = key;
      _page = 1;
      _search.clear();
      _rows = widget.api.managementList(key, '', 1);
    });
  }

  void _message(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    final key = _key;
    if (key == null || _busy) return;
    setState(() => _busy = true);
    try {
      final schema = await widget.api.managementSchema(key);
      if (!mounted) return;
      final saved = await showDialog<bool>(context: context, barrierDismissible: false,
        builder: (_) => _ManagementForm(api: widget.api, resource: key,
          fields: _maps(schema['fields']), row: row));
      if (saved == true && mounted) {
        _message('Saved successfully.');
        _load();
        widget.onChanged?.call();
      }
    } catch (e) {
      _message(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final key = _key;
    if (key == null || _busy) return;
    final id = row['id'] as int;
    setState(() => _busy = true);
    try {
      final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
        title: Text('Permanently delete ${row['label']}?'),
        content: Text(key == 'patients'
          ? 'This removes the account and its personal data if there is no protected booking, payment, order or family history. This cannot be undone. Deactivate the account instead if you need to retain its data.'
          : 'This cannot be undone. Linked records may prevent deletion.'),
        actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
            onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Delete permanently'))]));
      if (confirmed != true || !mounted) return;
      await widget.api.managementDelete(key, id);
      if (!mounted) return;
      _message('Deleted successfully.');
      _page = 1;
      _load();
      widget.onChanged?.call();
    } catch (e) {
      _message(e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _index, builder: (context, snap) {
      if (snap.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(snap.error.toString()), TextButton(onPressed: () => setState(() => _index = widget.api.managementIndex()), child: const Text('Retry'))]));
      if (!snap.hasData) return const Center(child: CircularProgressIndicator());
      final resources = _maps(snap.data!['resources']);
      if (resources.isEmpty) return const Center(child: Text('No management permissions.'));
      final selected = resources.any((r) => r['key'] == _key) ? _key : null;
      return Column(children: [
        Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Manage data', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(initialValue: selected, isExpanded: true,
            decoration: const InputDecoration(labelText: 'Choose a resource'),
            items: resources.map((r) => DropdownMenuItem<String>(value: r['key'] as String, child: Text(r['label'].toString()))).toList(),
            onChanged: _busy ? null : _select),
          if (selected != null) ...[
            const SizedBox(height: 8),
            TextField(controller: _search, onSubmitted: (_) { _page = 1; _load(); },
              decoration: InputDecoration(labelText: 'Search records', suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: () { _page = 1; _load(); }))),
          ],
        ])),
        if (_busy) const LinearProgressIndicator(),
        if (selected == null) const Expanded(child: Center(child: Text('Choose a resource to add, edit or delete records.')))
        else Expanded(child: FutureBuilder<Map<String, dynamic>>(future: _rows, builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          if (snap.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(snap.error.toString()), TextButton(onPressed: _load, child: const Text('Retry'))]));
          final data = snap.data ?? {};
          final rows = _maps(data['results']);
          final p = Map<String, dynamic>.from(data['permissions'] as Map? ?? {});
          final total = data['count'] as int? ?? 0;
          final size = data['page_size'] as int? ?? 40;
          return Column(children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
              Expanded(child: Text('$total records')),
              IconButton(tooltip: 'Refresh', onPressed: _busy ? null : _load, icon: const Icon(Icons.refresh)),
              if (p['add'] == true) FilledButton.icon(onPressed: _busy ? null : () => _edit(), icon: const Icon(Icons.add), label: const Text('Add new')),
            ])),
            Expanded(child: rows.isEmpty ? const Center(child: Text('No records found.')) : ListView.builder(
              padding: const EdgeInsets.all(16), itemCount: rows.length, itemBuilder: (context, i) {
                final row = rows[i];
                final values = Map<String, dynamic>.from(row['values'] as Map);
                return Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${row['label']} · #${row['id']}', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  for (final entry in values.entries.where((e) => e.value != null && e.value.toString().isNotEmpty).take(6))
                    Text('${entry.key.replaceAll('_', ' ')}: ${entry.value}', maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    if (p['change'] == true) OutlinedButton.icon(onPressed: _busy ? null : () => _edit(row), icon: const Icon(Icons.edit_outlined), label: const Text('Edit')),
                    if (p['delete'] == true) TextButton.icon(onPressed: _busy ? null : () => _delete(row), icon: const Icon(Icons.delete_outline), label: const Text('Delete'), style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error)),
                  ]),
                ])));
              })),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(tooltip: 'Previous page', onPressed: _busy || _page <= 1 ? null : () { _page--; _load(); }, icon: const Icon(Icons.chevron_left)),
              Text('Page $_page'),
              IconButton(tooltip: 'Next page', onPressed: _busy || _page * size >= total ? null : () { _page++; _load(); }, icon: const Icon(Icons.chevron_right)),
            ]),
          ]);
        })),
      ]);
    });
}

class _ManagementForm extends StatefulWidget {
  const _ManagementForm({required this.api, required this.resource, required this.fields, this.row});
  final AdminApiService api;
  final String resource;
  final List<Map<String, dynamic>> fields;
  final Map<String, dynamic>? row;
  @override
  State<_ManagementForm> createState() => _ManagementFormState();
}

class _ManagementFormState extends State<_ManagementForm> {
  final _form = GlobalKey<FormState>();
  final _values = <String, dynamic>{};
  final _initial = <String, dynamic>{};
  bool _saving = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    final existing = Map<String, dynamic>.from(widget.row?['values'] as Map? ?? {});
    for (final f in widget.fields) {
      final name = f['name'] as String;
      final raw = existing.containsKey(name) ? existing[name] : f['default'];
      final value = f['kind'] == 'bool' ? raw == true : raw?.toString() ?? '';
      _values[name] = value;
      _initial[name] = value;
    }
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    final payload = <String, dynamic>{};
    for (final f in widget.fields) {
      final name = f['name'] as String;
      final value = _values[name];
      if (widget.row != null && value == _initial[name]) continue;
      if (value == '' && f['nullable'] == true) {
        payload[name] = null;
      } else if (value == '' && f['blank'] != true && f['required'] != true && widget.row == null) {
        continue;
      } else {
        payload[name] = value;
      }
    }
    if (widget.row != null && payload.isEmpty) { Navigator.pop(context, false); return; }
    setState(() { _saving = true; _error = null; });
    try {
      await widget.api.managementSave(widget.resource, widget.row?['id'] as int?, payload);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() { _saving = false; _error = e.toString(); });
    }
  }

  Widget _field(Map<String, dynamic> f) {
    final name = f['name'] as String;
    final label = '${f['label']}${f['required'] == true ? ' *' : ''}';
    final kind = f['kind'];
    final helper = f['help']?.toString() ?? '';
    if (kind == 'bool') return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label), value: _values[name] == true, onChanged: _saving ? null : (v) => setState(() => _values[name] = v));
    String? validate(String? v) => f['required'] == true && (v == null || v.trim().isEmpty) ? 'Required' : null;
    if (kind == 'choice') {
      final choices = _maps(f['choices']);
      final current = _values[name].toString();
      if (current.isNotEmpty && !choices.any((c) => c['value'].toString() == current)) choices.add({'value': current, 'label': current});
      return DropdownButtonFormField<String>(initialValue: current.isEmpty ? null : current, isExpanded: true,
        decoration: InputDecoration(labelText: label, helperText: helper.isEmpty ? null : helper, helperMaxLines: 3),
        items: [if (f['required'] != true) const DropdownMenuItem(value: '', child: Text('None')),
          for (final c in choices.where((c) => c['value'].toString().isNotEmpty)) DropdownMenuItem(value: c['value'].toString(), child: Text(c['label'].toString(), overflow: TextOverflow.ellipsis))],
        onChanged: _saving ? null : (v) => _values[name] = v ?? '', validator: validate);
    }
    return TextFormField(initialValue: _values[name].toString(), enabled: !_saving,
      decoration: InputDecoration(labelText: label, hintText: kind == 'time' ? 'HH:MM' : null, helperText: helper.isEmpty ? null : helper, helperMaxLines: 3),
      keyboardType: kind == 'number' ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
      maxLines: kind == 'multiline' ? 3 : 1, onChanged: (v) => _values[name] = v.trim(), validator: validate);
  }

  @override
  Widget build(BuildContext context) => PopScope(canPop: !_saving, child: AlertDialog(
    title: Text(widget.row == null ? 'Add ${widget.resource.replaceAll('-', ' ')}' : 'Edit ${widget.row!['label']}'),
    content: SizedBox(width: 520, child: SingleChildScrollView(child: Form(key: _form, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Fields marked * are required.'),
      for (final f in widget.fields) Padding(padding: const EdgeInsets.only(top: 12), child: _field(f)),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      if (_saving) const LinearProgressIndicator(),
    ])))),
    actions: [TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
      FilledButton(onPressed: _saving ? null : _save, child: Text(_saving ? 'Saving…' : 'Save'))],
  ));
}
