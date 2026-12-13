import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';
import '../../data/admin_api_service.dart';

enum AdminResourceKind {
  appointments,
  labBookings,
  orders,
  doctors,
  medicines,
  patients,
}

class _Config {
  const _Config(this.path, this.title, this.icon, this.search, this.filters);
  final String path, title, search;
  final IconData icon;

  /// (label, query key, query value); an empty value means "All".
  final List<(String, String, String)> filters;
}

const _configs = {
  AdminResourceKind.appointments: _Config(
    'appointments',
    'Appointments',
    Icons.event_note_rounded,
    'Search patient, doctor, specialty or ID',
    [
      ('All', 'status', ''),
      ('Pending', 'status', 'pending'),
      ('Confirmed', 'status', 'confirmed'),
      ('Completed', 'status', 'completed'),
      ('Declined', 'status', 'declined'),
      ('Cancelled', 'status', 'cancelled'),
    ],
  ),
  AdminResourceKind.labBookings: _Config(
    'lab-bookings',
    'Lab bookings',
    Icons.biotech_rounded,
    'Search patient, test, center or ID',
    [
      ('All', 'status', ''),
      ('Pending', 'status', 'pending'),
      ('Confirmed', 'status', 'confirmed'),
      ('Processing', 'status', 'processing'),
      ('Completed', 'status', 'completed'),
      ('Declined', 'status', 'declined'),
      ('Cancelled', 'status', 'cancelled'),
    ],
  ),
  AdminResourceKind.orders: _Config(
    'medicine-orders',
    'Medicine orders',
    Icons.local_shipping_rounded,
    'Search patient, address or order ID',
    [
      ('All', 'status', ''),
      ('New', 'status', 'placed'),
      ('Processing', 'status', 'processing'),
      ('Out for delivery', 'status', 'dispatched'),
      ('Delivered', 'status', 'delivered'),
      ('Cancelled', 'status', 'cancelled'),
    ],
  ),
  AdminResourceKind.doctors: _Config(
    'doctors',
    'Doctors',
    Icons.medical_services_rounded,
    'Search name, specialty or hospital',
    [
      ('All', 'active', ''),
      ('Active', 'active', 'true'),
      ('Hidden', 'active', 'false'),
    ],
  ),
  AdminResourceKind.medicines: _Config(
    'medicines',
    'Medicines',
    Icons.medication_rounded,
    'Search brand, generic or manufacturer',
    [
      ('All', 'stock', ''),
      ('In stock', 'stock', 'in'),
      ('Out of stock', 'stock', 'out'),
    ],
  ),
  AdminResourceKind.patients: _Config(
    'patients',
    'Patients',
    Icons.groups_rounded,
    'Search name, username, email or phone',
    [],
  ),
};

const _actionLabels = {
  'confirmed': ('Confirm', Icons.check_circle_outline_rounded),
  'declined': ('Decline', Icons.block_rounded),
  'cancelled': ('Cancel', Icons.cancel_outlined),
  'completed': ('Complete', Icons.task_alt_rounded),
  'processing': ('Start processing', Icons.autorenew_rounded),
  'dispatched': ('Dispatch', Icons.local_shipping_outlined),
  'delivered': ('Delivered', Icons.inventory_2_outlined),
};

/// Searchable, filterable management list for one admin resource.
class AdminResourceTab extends StatefulWidget {
  const AdminResourceTab({
    super.key,
    required this.kind,
    required this.api,
    this.onChanged,
    this.onManage,
  });

  final AdminResourceKind kind;
  final AdminApiService api;
  final VoidCallback? onChanged;
  final VoidCallback? onManage;

  @override
  State<AdminResourceTab> createState() => _AdminResourceTabState();
}

class _AdminResourceTabState extends State<AdminResourceTab>
    with AutomaticKeepAliveClientMixin {
  final _search = TextEditingController();
  Timer? _debounce;
  int _filter = 0;
  int _limit = 50;
  Future<AdminPage>? _future;
  final Set<int> _busy = {};

  _Config get _config => _configs[widget.kind]!;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _load() {
    final filters = _config.filters;
    final selected = filters.isEmpty ? null : filters[_filter];
    setState(() {
      _future = widget.api.list(
        _config.path,
        query: _search.text,
        limit: _limit,
        filters: selected == null || selected.$3.isEmpty
            ? const {}
            : {selected.$2: selected.$3},
      );
    });
  }

  void _onSearch(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        _limit = 50;
        _load();
      }
    });
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _update(
    int id,
    Map<String, dynamic> changes,
    String done,
  ) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await widget.api.update(_config.path, id, changes);
      if (!mounted) return;
      _snack(done);
      _load();
      widget.onChanged?.call();
    } on ApiException catch (e) {
      if (mounted) _snack(e.message);
    } catch (_) {
      if (mounted) _snack('Could not save the change. Please try again.');
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  Future<void> _changeStatus(Map<String, dynamic> row, String status) async {
    final label = _actionLabels[status]?.$1 ?? status;
    if (status == 'declined' || status == 'cancelled') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('$label #${row['id']}?'),
          content: const Text(
            'The patient will see this status change in their notifications.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: danger),
              onPressed: () => Navigator.pop(context, true),
              child: Text(label),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _update(row['id'] as int, {
      'status': status,
    }, '#${row['id']} updated to $status.');
  }

  Future<void> _editAmount(
    Map<String, dynamic> row,
    String field,
    String title,
  ) async {
    final controller = TextEditingController(
      text: row[field]?.toString() ?? '',
    );
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: '৳ ',
            labelText: 'Amount',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // The controller is left to the garbage collector: the dialog may still be
    // animating out and using it.
    if (value == null || value.isEmpty) return;
    if (double.tryParse(value) == null) {
      _snack('Enter a valid number.');
      return;
    }
    await _update(row['id'] as int, {field: value}, 'Saved.');
  }

  Widget _toolbar() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.onManage != null) ...[
          FilledButton.icon(onPressed: widget.onManage, icon: const Icon(Icons.edit_note_rounded), label: Text('Manage ${_config.title.toLowerCase()}')),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _search,
          onChanged: _onSearch,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: _config.search,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _search.clear();
                      _load();
                    },
                  ),
          ),
        ),
        if (_config.filters.isNotEmpty) ...[
          const SizedBox(height: 10),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _config.filters.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) => ChoiceChip(
                label: Text(_config.filters[i].$1),
                selected: _filter == i,
                onSelected: (_) {
                  _filter = i;
                  _limit = 50;
                  _load();
                },
              ),
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        _toolbar(),
        Expanded(
          child: FutureBuilder<AdminPage>(
            future: _future,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snap.hasError) {
                return Center(
                  child: EmptyState(
                    icon: Icons.lock_outline_rounded,
                    title: 'Could not load ${_config.title.toLowerCase()}',
                    message: snap.error.toString(),
                    actionLabel: 'Retry',
                    onAction: _load,
                  ),
                );
              }
              final page = snap.data!;
              if (page.rows.isEmpty) {
                return Center(
                  child: EmptyState(
                    icon: _config.icon,
                    title: 'No ${_config.title.toLowerCase()} found',
                    message: 'Try another filter or search term.',
                  ),
                );
              }
              return RefreshIndicator(
                onRefresh: () async => _load(),
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                  itemCount: page.rows.length + 2,
                  itemBuilder: (context, i) {
                    if (i == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8, left: 4),
                        child: Text(
                          'Showing ${page.rows.length} of ${page.count}',
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                      );
                    }
                    if (i == page.rows.length + 1) {
                      return page.rows.length < page.count && _limit < 200
                          ? Center(
                              child: TextButton.icon(
                                onPressed: () {
                                  _limit = 200;
                                  _load();
                                },
                                icon: const Icon(Icons.expand_more_rounded),
                                label: const Text('Load more'),
                              ),
                            )
                          : const SizedBox(height: 8);
                    }
                    final row = page.rows[i - 1];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _tile(row),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------ row tiles

  String _date(String? iso, {bool time = true}) {
    final d = DateTime.tryParse(iso ?? '')?.toLocal();
    if (d == null) return iso ?? '—';
    final local = MaterialLocalizations.of(context);
    return time
        ? '${local.formatMediumDate(d)} • ${TimeOfDay.fromDateTime(d).format(context)}'
        : local.formatMediumDate(d);
  }

  String _clock(String? hhmmss) {
    final parts = (hhmmss ?? '').split(':');
    if (parts.length < 2) return hhmmss ?? '';
    final t = TimeOfDay(
      hour: int.tryParse(parts[0]) ?? 0,
      minute: int.tryParse(parts[1]) ?? 0,
    );
    return t.format(context);
  }

  Widget _statusActions(Map<String, dynamic> row) {
    final next = (row['next_statuses'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    if (next.isEmpty) return const SizedBox.shrink();
    final busy = _busy.contains(row['id']);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final status in next)
            status == 'declined' || status == 'cancelled'
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: danger,
                      side: BorderSide(color: danger.withValues(alpha: .4)),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: busy ? null : () => _changeStatus(row, status),
                    icon: Icon(
                      _actionLabels[status]?.$2 ?? Icons.edit,
                      size: 18,
                    ),
                    label: Text(_actionLabels[status]?.$1 ?? status),
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: busy ? null : () => _changeStatus(row, status),
                    icon: Icon(
                      _actionLabels[status]?.$2 ?? Icons.edit,
                      size: 18,
                    ),
                    label: Text(_actionLabels[status]?.$1 ?? status),
                  ),
        ],
      ),
    );
  }

  Widget _info(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: muted, fontSize: 13, height: 1.3),
          ),
        ),
      ],
    ),
  );

  Widget _header(
    IconData icon,
    String title,
    String subtitle,
    Widget trailing,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconBadge(icon: icon, size: 42),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: navy,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(color: muted, fontSize: 12.5),
            ),
          ],
        ),
      ),
      const SizedBox(width: 8),
      trailing,
    ],
  );

  Widget _tile(Map<String, dynamic> row) {
    switch (widget.kind) {
      case AdminResourceKind.appointments:
        return GlassCard(
          blur: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                Icons.event_note_rounded,
                '#${row['id']} • ${row['patient']}',
                'with ${row['doctor']} (${row['specialty']})',
                StatusPill(
                  label: row['status_label']?.toString() ?? '',
                  color: StatusPill.colorFor(row['status'].toString()),
                ),
              ),
              _info(
                Icons.schedule_rounded,
                '${row['date'] ?? row['day']} • ${_clock(row['time']?.toString())} • ${row['consultation_type'] == 'video' ? 'Video call' : 'In-person visit'}',
              ),
              _info(Icons.local_hospital_outlined, '${row['hospital']}'),
              _info(
                Icons.payments_outlined,
                '৳${row['fee']} • ${row['payment_status'] ?? 'No payment record'}${row['payment_method'] == null ? '' : ' (${row['payment_method']})'}',
              ),
              if ((row['note']?.toString() ?? '').isNotEmpty)
                _info(Icons.notes_rounded, row['note'].toString()),
              _statusActions(row),
            ],
          ),
        );
      case AdminResourceKind.labBookings:
        return GlassCard(
          blur: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                Icons.biotech_rounded,
                '#${row['id']} • ${row['test']}',
                '${row['patient']} • ${row['center']}',
                StatusPill(
                  label: row['status_label']?.toString() ?? '',
                  color: StatusPill.colorFor(row['status'].toString()),
                ),
              ),
              _info(
                Icons.schedule_rounded,
                _date(row['starts_at']?.toString()),
              ),
              _info(
                row['collection_method'] == 'home'
                    ? Icons.home_outlined
                    : Icons.store_mall_directory_outlined,
                row['collection_method'] == 'home'
                    ? 'Home collection: ${row['address']}'
                    : 'Visit diagnostic center',
              ),
              _info(
                Icons.payments_outlined,
                '৳${row['fee']}${row['payment_method'] == null ? '' : ' • ${row['payment_method']}'}',
              ),
              _info(
                row['has_report'] == true
                    ? Icons.picture_as_pdf_rounded
                    : Icons.hourglass_empty_rounded,
                row['has_report'] == true
                    ? 'Report uploaded'
                    : 'Report not uploaded yet (send it from the admin portal)',
              ),
              _statusActions(row),
            ],
          ),
        );
      case AdminResourceKind.orders:
        final items = (row['items'] as List? ?? const [])
            .whereType<Map>()
            .toList();
        return GlassCard(
          blur: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                Icons.local_shipping_rounded,
                'Order #${row['id']} • ${row['patient']}',
                _date(row['created_at']?.toString()),
                StatusPill(
                  label: row['status_label']?.toString() ?? '',
                  color: StatusPill.colorFor(row['status'].toString()),
                ),
              ),
              _info(
                Icons.medication_outlined,
                items.map((i) => '${i['name']} × ${i['quantity']}').join(', '),
              ),
              _info(
                Icons.location_on_outlined,
                row['delivery_address']?.toString() ?? '',
              ),
              _info(
                Icons.payments_outlined,
                '৳${row['total']} • ${row['payment_status']} (${row['payment_method']})',
              ),
              if ((row['note']?.toString() ?? '').isNotEmpty)
                _info(Icons.notes_rounded, row['note'].toString()),
              _statusActions(row),
            ],
          ),
        );
      case AdminResourceKind.doctors:
        final active = row['is_active'] == true;
        return GlassCard(
          blur: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Avatar(
                    url: row['photo_url']?.toString(),
                    icon: Icons.person_rounded,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['full_name'].toString(),
                          style: const TextStyle(
                            color: navy,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          '${row['specialty']} • ${row['hospital']}',
                          style: const TextStyle(color: muted, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: active,
                    onChanged: _busy.contains(row['id'])
                        ? null
                        : (v) => _update(
                            row['id'] as int,
                            {'is_active': v},
                            v
                                ? '${row['full_name']} is visible to patients.'
                                : '${row['full_name']} is hidden from patients.',
                          ),
                  ),
                ],
              ),
              _info(
                Icons.school_outlined,
                '${row['qualifications']} • ${row['experience_years']} years',
              ),
              _info(
                Icons.star_rounded,
                row['rating'] == null
                    ? 'Not rated'
                    : '${row['rating']} (${row['rating_count']} reviews)',
              ),
              _info(
                Icons.event_available_outlined,
                '${row['appointments'] ?? 0} appointments • ${row['slots'] ?? 0} weekly slots',
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  StatusPill(label: active ? 'Active' : 'Inactive'),
                  const Spacer(),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: _busy.contains(row['id'])
                        ? null
                        : () => _editAmount(
                            row,
                            'consultation_fee',
                            'Consultation fee',
                          ),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: Text('৳${row['consultation_fee']}'),
                  ),
                ],
              ),
            ],
          ),
        );
      case AdminResourceKind.medicines:
        final inStock = row['in_stock'] == true;
        return GlassCard(
          blur: false,
          child: Row(
            children: [
              _Avatar(
                url: row['image_url']?.toString(),
                icon: Icons.medication_rounded,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      row['name'].toString(),
                      style: const TextStyle(
                        color: navy,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${row['generic_name']} • ${row['category']}',
                      style: const TextStyle(color: muted, fontSize: 12.5),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        StatusPill(
                          label: inStock ? 'In stock' : 'Out of stock',
                        ),
                        if (row['requires_prescription'] == true)
                          const StatusPill(
                            label: 'Rx',
                            color: Color(0xFF7048E8),
                            icon: Icons.receipt_long_rounded,
                          ),
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar: const Icon(Icons.edit_outlined, size: 15),
                          label: Text('৳${row['price']}'),
                          onPressed: _busy.contains(row['id'])
                              ? null
                              : () => _editAmount(row, 'price', 'Price'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Switch(
                value: inStock,
                onChanged: _busy.contains(row['id'])
                    ? null
                    : (v) => _update(
                        row['id'] as int,
                        {'in_stock': v},
                        v
                            ? '${row['name']} marked in stock.'
                            : '${row['name']} marked out of stock.',
                      ),
              ),
            ],
          ),
        );
      case AdminResourceKind.patients:
        return GlassCard(
          blur: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(
                Icons.person_rounded,
                row['name'].toString(),
                '@${row['username']} • joined ${_date(row['joined']?.toString(), time: false)}',
                StatusPill(
                  label: row['is_active'] == true ? 'Active' : 'Inactive',
                ),
              ),
              if ((row['email']?.toString() ?? '').isNotEmpty)
                _info(Icons.mail_outline_rounded, row['email'].toString()),
              if ((row['phone']?.toString() ?? '').isNotEmpty)
                _info(Icons.phone_outlined, row['phone'].toString()),
              _info(
                Icons.badge_outlined,
                [
                  if (row['age'] != null) '${row['age']} yrs',
                  if ((row['gender']?.toString() ?? '').isNotEmpty)
                    row['gender'].toString(),
                  if ((row['blood_group']?.toString() ?? '').isNotEmpty)
                    'Blood ${row['blood_group']}',
                ].join(' • ').ifEmpty('Profile incomplete'),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _CountChip(
                    Icons.event_note_rounded,
                    '${row['appointments']} appointments',
                  ),
                  _CountChip(
                    Icons.biotech_rounded,
                    '${row['lab_bookings']} lab bookings',
                  ),
                  _CountChip(
                    Icons.local_shipping_rounded,
                    '${row['orders']} orders',
                  ),
                ],
              ),
            ],
          ),
        );
    }
  }
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

class _CountChip extends StatelessWidget {
  const _CountChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: mint,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: cardBorder),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: green),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: navy,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.icon});
  final String? url;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    var link = url;
    if (link != null && link.startsWith('/'))
      link = '${ApiConfig.baseUrl}$link';
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 52,
        height: 52,
        color: mint,
        child: link == null || link.isEmpty
            ? Icon(icon, color: green.withValues(alpha: .7), size: 28)
            : Image.network(
                link,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) =>
                    Icon(icon, color: green.withValues(alpha: .7), size: 28),
              ),
      ),
    );
  }
}
