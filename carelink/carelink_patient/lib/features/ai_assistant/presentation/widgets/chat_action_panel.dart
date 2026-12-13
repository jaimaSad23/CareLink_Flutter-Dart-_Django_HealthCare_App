import '../../../../core/network/cached_network_image.dart';
import '../../../medicines/presentation/widgets/medicine_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';
import '../../../payments/presentation/widgets/payment_method_card.dart';
import '../../../doctors/presentation/widgets/doctor_avatar.dart';
import '../../../doctors/presentation/widgets/weekly_slot_picker.dart';
import '../../../labs/presentation/widgets/lab_offering_selector.dart';
import '../../../labs/presentation/widgets/lab_collection_selector.dart';
import '../../../cart/data/medicine_cart_service.dart';
import '../../../cart/data/lab_cart_service.dart';
import '../../../doctors/data/doctor_api_service.dart';
import '../../../doctors/domain/doctor.dart';
import '../../../doctors/data/doctor_slot_service.dart';
import '../../../doctors/domain/doctor_slot.dart';
import 'prescription_card.dart';
import 'chat_receipt_card.dart';
import '../../../labs/data/lab_api_service.dart';
import '../../../medicines/data/medicine_api_service.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../labs/domain/lab_models.dart';
import '../../../labs/presentation/utils/lab_formatters.dart';
import '../../../labs/presentation/widgets/lab_slot_picker.dart';
import '../../domain/chat_message.dart';

/// Actions are driven by validated server metadata, not parsed AI prose.
class ChatActionPanel extends StatefulWidget {
  const ChatActionPanel({
    super.key,
    required this.message,
    required this.enabled,
    required this.onSay,
    required this.onSelection,
    required this.onBusy,
    required this.onResult,
    required this.onSlotPicked,
  });
  final ChatMessage message;
  final bool enabled;
  final ValueChanged<String> onSay;
  final ValueChanged<int?> onSlotPicked;
  final ChatResultCallback onResult;
  final void Function(String command, String label) onSelection;
  final ValueChanged<bool> onBusy;
  @override
  State<ChatActionPanel> createState() => _ChatActionPanelState();
}

class _ChatActionPanelState extends State<ChatActionPanel>
    with AutomaticKeepAliveClientMixin {
  final Set<int> _medSelected = {}, _medAttempted = {}, _testSelected = {};
  final Map<int, int> _qty = {};
  bool _working = false, _showLabs = false, _doctorAnswered = false;
  Future<List<Doctor>>? _doctorFuture;
  Future<List<DoctorSlot>>? _slotFuture;
  String? _doctorDay;
  int? _labVoiceDay;
  String _doctorMode = 'video';
  int? _doctorSlot;
  Future<List<Doctor>>? _profileFuture;
  Future<List<Doctor>>? _matchesFuture;
  @override
  bool get wantKeepAlive => true;
  List<MedicineItem> get medicines => widget.message.medicines ?? [];
  List<Map<String, dynamic>> get tests {
    final raw = widget.message.actions['tests'];
    return raw is List
        ? raw.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
        : [];
  }

  String get specialist =>
      widget.message.actions['show_doctors']?.toString() ?? '';
  int? get scheduleDoctor => widget.message.actions['show_slots'] is int
      ? widget.message.actions['show_slots'] as int
      : null;
  bool get active => widget.enabled && !_working;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < medicines.length; i++) {
      final n = medicines[i].cartQuantity;
      if (n != null && n >= 1 && n <= 10) _qty[i] = n;
    }
    if (specialist.isNotEmpty) _doctorFuture = _loadDoctors();
    if (scheduleDoctor != null)
      _slotFuture = DoctorSlotService.getAvailableSlots(scheduleDoctor!);
    if (profileDoctor != null) _profileFuture = _doctorsById([profileDoctor!]);
    if (matchIds.isNotEmpty) _matchesFuture = _doctorsById(matchIds);
  }

  int? get profileDoctor => widget.message.actions['doctor_profile'] is int
      ? widget.message.actions['doctor_profile'] as int
      : null;
  List<int> get matchIds =>
      (widget.message.actions['doctor_matches'] as List?)
          ?.whereType<int>()
          .toList() ??
      const [];
  List<String> get specialtyOptions =>
      (widget.message.actions['specialties'] as List?)
          ?.map((e) => e.toString())
          .toList() ??
      const [];
  List<Map<String, dynamic>> get labTests =>
      (widget.message.actions['lab_tests'] as List?)
          ?.whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList() ??
      const [];
  List<Map<String, dynamic>> get medicineInfo =>
      (widget.message.actions['medicine_info'] as List?)
          ?.whereType<Map>()
          .map((m) => Map<String, dynamic>.from(m))
          .toList() ??
      const [];

  /// Active doctors in the order of [ids].
  Future<List<Doctor>> _doctorsById(List<int> ids) async {
    final rows = (await DoctorApiService.getDoctors())
        .where((d) => d.isActive && ids.contains(d.id))
        .toList();
    rows.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
    return rows;
  }

  Future<List<Doctor>> _loadDoctors() async {
    final rows = (await DoctorApiService.getDoctors())
        .where(
          (d) =>
              d.isActive &&
              d.specialty.trim().toLowerCase() ==
                  specialist.trim().toLowerCase(),
        )
        .toList();
    final rawIds = widget.message.actions['doctor_ids'];
    if (rawIds is List) {
      final ids = rawIds.whereType<int>().toList();
      rows.retainWhere((d) => ids.contains(d.id));
      rows.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
      return rows;
    }
    rows.sort((a, b) {
      final rating = (b.rating ?? -1).compareTo(a.rating ?? -1);
      return rating != 0 ? rating : b.ratingCount.compareTo(a.ratingCount);
    });
    return rows.take(5).toList();
  }

  void _busy(bool value) {
    if (mounted) setState(() => _working = value);
    widget.onBusy(value);
  }

  Future<void> _addMedicines() async {
    if (!active || _medSelected.isEmpty) return;
    final indexes = _medSelected
        .where((i) => !_medAttempted.contains(i))
        .toList();
    if (indexes.any(
      (i) =>
          medicines[i].inStock &&
          medicines[i].medicineId != null &&
          _qty[i] == null,
    ))
      return;
    _busy(true);
    final added = <String>[],
        unavailable = <String>[],
        unmatched = <String>[],
        failed = <String>[];
    try {
      for (final i in indexes) {
        final med = medicines[i];
        // Do not automatically retry writes: a timed-out request may already have succeeded.
        _medAttempted.add(i);
        if (med.medicineId == null) {
          unmatched.add(med.name);
          continue;
        }
        if (!med.inStock) {
          unavailable.add(med.name);
          continue;
        }
        try {
          final current = await MedicineApiService().getMedicineById(
            med.medicineId!,
          );
          if (!current.inStock) {
            unavailable.add(med.name);
            continue;
          }
          if (current.name.toLowerCase().replaceAll(RegExp(r'\s+'), '') !=
              med.name.toLowerCase().replaceAll(RegExp(r'\s+'), '')) {
            unmatched.add(med.name);
            continue;
          }
          await MedicineCartService.add(med.medicineId!, _qty[i]!);
          added.add('${med.name} (${_qty[i]} catalogue unit(s))');
        } on ApiException catch (e) {
          if (e.message.toLowerCase().contains('unavailable')) {
            unavailable.add(med.name);
          } else {
            failed.add(med.name);
          }
        } catch (_) {
          failed.add(med.name);
        }
      }
      widget.onResult(
        added.isEmpty
            ? 'No medicines were added to your cart.'
            : 'Added ${added.length} medicine${added.length == 1 ? '' : 's'} to your cart.',
        ChatReceipt.medicineCart(
          added: added,
          unavailable: unavailable,
          unmatched: unmatched,
          failed: failed,
        ),
      );
    } finally {
      _busy(false);
      if (mounted) setState(() => _medSelected.clear());
    }
  }

  Widget _section(String title, List<Widget> children, {bool pick = false}) => Container(
    margin: const EdgeInsets.fromLTRB(0, 2, 0, 12),
    decoration: BoxDecoration(
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE2EEE9)),
      boxShadow: [
        BoxShadow(
          color: const Color(0xFF0A5C49).withValues(alpha: .07),
          blurRadius: 16,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
          decoration: const BoxDecoration(
            color: Color(0xFFF4FAF7),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(bottom: BorderSide(color: Color(0xFFE2EEE9))),
          ),
          child: Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: green,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .1,
                  ),
                ),
              ),

            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    ),
  );
  Widget _medSection() => _section('Medicines on your prescription', [
    const Text(
      'Verify the extracted instructions with a pharmacist. Choose catalogue sale units, not doses.',
      style: TextStyle(color: muted, fontSize: 12),
    ),
    CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      title: const Text('Select all medicines'),
      value:
          medicines
              .asMap()
              .keys
              .where((i) => !_medAttempted.contains(i))
              .every(_medSelected.contains) &&
          _medSelected.isNotEmpty,
      onChanged: active
          ? (v) => setState(() {
              _medSelected.clear();
              if (v == true)
                _medSelected.addAll(
                  medicines.asMap().keys.where(
                    (i) => !_medAttempted.contains(i),
                  ),
                );
            })
          : null,
    ),
    for (var i = 0; i < medicines.length; i++) ...[
      PrescriptionMedicineCard(
        medicine: medicines[i],
        selected: _medSelected.contains(i),
        onSelected: active && !_medAttempted.contains(i)
            ? (v) => setState(() {
                if (v == true) {
                  _medSelected.add(i);
                } else {
                  _medSelected.remove(i);
                }
              })
            : null,
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Text(
          medicines[i].medicineId == null
              ? 'Not matched in CareLink catalogue'
              : medicines[i].inStock
              ? 'Available when analyzed'
              : 'Out of stock when analyzed',
          style: TextStyle(
            color: medicines[i].inStock ? green : muted,
            fontSize: 12,
          ),
        ),
      ),
      if (medicines[i].medicineId != null &&
          medicines[i].inStock &&
          !_medAttempted.contains(i)) ...[
        Text(
          'Catalogue unit: ${medicines[i].dosageForm}',
          style: const TextStyle(fontSize: 12, color: muted),
        ),
        DropdownButton<int>(
          isExpanded: true,
          value: _qty[i],
          hint: const Text('Confirm cart quantity'),
          items: List.generate(
            10,
            (n) => DropdownMenuItem(
              value: n + 1,
              child: Text('${n + 1} catalogue unit(s)'),
            ),
          ),
          onChanged: active
              ? (v) {
                  if (v != null) setState(() => _qty[i] = v);
                }
              : null,
        ),
      ],
      if (_medAttempted.contains(i))
        const Text(
          'Processed. Review your cart or the reply below.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
    ],
    FilledButton.icon(
      onPressed: active && _medSelected.isNotEmpty
          ? () {
              if (_medSelected.any(
                (i) =>
                    medicines[i].medicineId != null &&
                    medicines[i].inStock &&
                    _qty[i] == null,
              )) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Confirm the quantity of each selected available medicine first.',
                    ),
                  ),
                );
                return;
              }
              _addMedicines();
            }
          : null,
      icon: const Icon(Icons.shopping_cart_outlined),
      label: const Text('Add to medicine cart'),
    ),
  ]);
  Widget _labSection() => _section('Tests ordered on your prescription', [
    const Text(
      'Select the tests you want to schedule. Only tests matched to the CareLink catalogue can be booked.',
      style: TextStyle(color: muted, fontSize: 12),
    ),
    for (var i = 0; i < tests.length; i++)
      Container(
        margin: const EdgeInsets.only(top: 7),
        decoration: BoxDecoration(
          color: const Color(0xFFF3FAF7),
          border: Border.all(color: cardBorder),
          borderRadius: BorderRadius.circular(12),
        ),
        child: CheckboxListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 8),
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(tests[i]['name'].toString()),
          subtitle: tests[i]['test_id'] == null
              ? const Text('No exact catalogue match')
              : null,
          value: _testSelected.contains(i),
          onChanged: active && !_showLabs && tests[i]['test_id'] is int
              ? (v) => setState(() {
                  if (v == true) {
                    _testSelected.add(i);
                  } else {
                    _testSelected.remove(i);
                  }
                })
              : null,
        ),
      ),
    if (!_showLabs)
      FilledButton.icon(
        onPressed: active && _testSelected.isNotEmpty
            ? () => setState(() => _showLabs = true)
            : null,
        icon: const Icon(Icons.science_outlined),
        label: const Text('Add to lab cart'),
      ),
    if (_showLabs) ...[
      const Text(
        'Choose a diagnostic center, an available schedule and your collection method for each selected test.',
        style: TextStyle(color: navy),
      ),
      for (final i in _testSelected)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: _LabScheduleCard(
            key: ValueKey('test-$i'),
            testId: tests[i]['test_id'] as int,
            name: tests[i]['name'].toString(),
            enabled: active,
            onBusy: _busy,
            onResult: widget.onResult,
          ),
        ),
    ],
  ]);
  Widget _doctorSection() => _section('Doctors • $specialist', [
    FutureBuilder<List<Doctor>>(
      future: _doctorFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const Center(child: CircularProgressIndicator());
        if (snap.hasError)
          return TextButton(
            onPressed: active
                ? () => setState(() => _doctorFuture = _loadDoctors())
                : null,
            child: const Text('Could not load doctors. Retry'),
          );
        final doctors = snap.data ?? [];
        if (doctors.isEmpty)
          return const Text(
            'No active doctors in this specialty are listed. Please consult an appropriate clinician.',
          );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final d in doctors)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DoctorRow(
                  number: widget.message.actions['doctor_ids'] is List
                      ? (widget.message.actions['doctor_ids'] as List).indexOf(
                              d.id,
                            ) +
                            1
                      : doctors.indexOf(d) + 1,
                  doctor: d,
                  onTap: active
                      ? () =>
                            widget.onSelection('doctor id ${d.id}', d.fullName)
                      : null,
                ),
              ),
          ],
        );
      },
    ),
  ], pick: true);
  Widget _scheduleSection() => _section('Available consultation schedules', [
    FutureBuilder<List<DoctorSlot>>(
      future: _slotFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const LinearProgressIndicator();
        if (snap.hasError)
          return TextButton(
            onPressed: active
                ? () => setState(
                    () => _slotFuture = DoctorSlotService.getAvailableSlots(
                      scheduleDoctor!,
                    ),
                  )
                : null,
            child: const Text('Could not load schedules. Retry'),
          );
        final ids =
            (widget.message.actions['slot_ids'] as List?)
                ?.whereType<int>()
                .toList() ??
            <int>[];
        final slots = (snap.data ?? <DoctorSlot>[])
            .where((s) => ids.contains(s.id))
            .toList();
        slots.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
        if (slots.isEmpty)
          return const Text(
            'No listed schedules remain available. Ask to see the doctor list again.',
          );
        final days = DoctorSlotService.weekdays.where((d) => slots.any((s) => s.dayOfWeek == d));
        final day = days.contains(_doctorDay) ? _doctorDay! : days.first;
        final modes = slots.where((s) => s.dayOfWeek == day).map((s) => s.consultationType).toSet();
        final mode = _doctorDay == day ? _doctorMode : (modes.contains(_doctorMode) ? _doctorMode : modes.first);
        final options = slots.where((s) => s.dayOfWeek == day && s.consultationType == mode).toList();
        final slot = options.isEmpty ? null : options.firstWhere((s) => s.id == _doctorSlot, orElse: () => options.first);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WeeklySlotPicker(
              slots: slots,
              selectedDay: day,
              selectedMode: mode,
              selectedSlotId: slot?.id,
              enabled: active,
              onDayChanged: (value) => setState(() { widget.onSlotPicked(null); _doctorDay = value; _doctorMode = mode; _doctorSlot = null; final dayModes = slots.where((s) => s.dayOfWeek == value).map((s) => s.consultationType).toSet(); if (!dayModes.contains(_doctorMode)) _doctorMode = dayModes.first; }),
              onModeChanged: (value) => setState(() { widget.onSlotPicked(null); _doctorDay = day; _doctorMode = value; _doctorSlot = null; }),
              onSlotChanged: (value) => setState(() { widget.onSlotPicked(value); _doctorDay = day; _doctorMode = mode; _doctorSlot = value; }),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: active && slot != null ? () => widget.onSelection(
                'slot id ${slot.id}',
                '${slot.dayOfWeek}, ${_shortTime(slot.startTime)} • ${slot.consultationType == 'video' ? 'Video' : 'In person'}',
              ) : null,
              child: const Text('Continue to booking'),
            ),
          ],
        );
      },
    ),
  ]);
  Widget _doctorProfileSection() => FutureBuilder<List<Doctor>>(
    future: _profileFuture,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return _section('Doctor details', [const LinearProgressIndicator()]);
      }
      final loaded = snap.data ?? const <Doctor>[];
      final doctor = loaded.isEmpty ? null : loaded.first;
      if (snap.hasError || doctor == null) {
        return _section('Doctor details', [
          TextButton(
            onPressed: () =>
                setState(() => _profileFuture = _doctorsById([profileDoctor!])),
            child: const Text('Could not load the doctor. Retry'),
          ),
        ]);
      }
      return Container(
        margin: const EdgeInsets.fromLTRB(0, 2, 0, 12),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
          borderRadius: BorderRadius.circular(22),
          boxShadow: elevatedShadow(.8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(gradient: heroGradient),
              child: Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: DoctorAvatar(doctor: doctor, size: 64),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          doctor.fullName,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 16.5,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          doctor.specialty,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .85),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              color: Color(0xFFFFD166),
                              size: 17,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              doctor.rating == null
                                  ? 'New'
                                  : '${doctor.rating} (${doctor.ratingCount})',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _InfoChip(Icons.local_hospital_outlined, doctor.hospital),
                      _InfoChip(
                        Icons.workspace_premium_outlined,
                        '${doctor.experienceYears} yrs experience',
                      ),
                      _InfoChip(
                        Icons.payments_outlined,
                        '৳${doctor.consultationFee.toStringAsFixed(0)} fee',
                      ),
                      if (doctor.qualifications.isNotEmpty)
                        _InfoChip(Icons.school_outlined, doctor.qualifications),
                    ],
                  ),
                  if (scheduleDoctor != null)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Text('Choose a consultation schedule below.', style: TextStyle(color: green)),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _matchesSection() => _section('Doctors with similar names', [
    FutureBuilder<List<Doctor>>(
      future: _matchesFuture,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done)
          return const LinearProgressIndicator();
        final doctors = snap.data ?? const <Doctor>[];
        if (snap.hasError || doctors.isEmpty) {
          return const Text(
            'No matching doctors are available right now.',
            style: TextStyle(color: muted),
          );
        }
        return Column(
          children: [
            for (var i = 0; i < doctors.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DoctorRow(
                  number: i + 1,
                  doctor: doctors[i],
                  onTap: active
                      ? () => widget.onSelection(
                          'doctor id ${doctors[i].id}',
                          doctors[i].fullName,
                        )
                      : null,
                ),
              ),
          ],
        );
      },
    ),
  ], pick: true);

  Widget _specialtySection() => _section('Choose a specialty', [
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in specialtyOptions)
          ActionChip(
            avatar: const Icon(
              Icons.medical_services_outlined,
              size: 16,
              color: green,
            ),
            label: Text(name),
            labelStyle: const TextStyle(
              color: navy,
              fontWeight: FontWeight.w700,
              fontSize: 12.5,
            ),
            backgroundColor: const Color(0xFFF4FAF7),
            side: const BorderSide(color: Color(0xFFD3EDE2)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            onPressed: active ? () => widget.onSay('show $name doctors') : null,
          ),
      ],
    ),
  ]);

  Widget _labTestsSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final test in labTests)
        _section(test['name']?.toString() ?? 'Lab test', [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if ((test['category']?.toString() ?? '').isNotEmpty)
                _InfoChip(Icons.category_outlined, test['category'].toString()),
              if ((test['sample_type']?.toString() ?? '').isNotEmpty)
                _InfoChip(
                  Icons.bloodtype_outlined,
                  test['sample_type'].toString(),
                ),
              if (test['report_hours'] != null)
                _InfoChip(
                  Icons.schedule_rounded,
                  'Report in ~${test['report_hours']} h',
                ),
              if (test['home_collection'] == true)
                const _InfoChip(Icons.home_outlined, 'Home collection'),
            ],
          ),
          if ((test['description']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              test['description'].toString(),
              style: const TextStyle(color: navy, height: 1.45),
            ),
          ],
          if ((test['preparation']?.toString() ?? '').isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: mint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.tips_and_updates_outlined,
                    size: 17,
                    color: green,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      test['preparation'].toString(),
                      style: const TextStyle(
                        color: muted,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  test['min_fee'] == null
                      ? 'Not currently offered'
                      : test['min_fee'] == test['max_fee']
                      ? '৳${test['min_fee']}'
                      : '৳${test['min_fee']} – ৳${test['max_fee']}',
                  style: const TextStyle(
                    color: navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (test['centers'] is int && (test['centers'] as int) > 0)
                Text(
                  '${test['centers']} centers',
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
            ],
          ),
          if (test['id'] is int && test['min_fee'] != null) ...[
            const SizedBox(height: 10),
            GradientButton(
              label: 'Add to lab cart',
              icon: Icons.add_shopping_cart_rounded,
              height: 46,
              onPressed: active
                  ? () => widget.onSelection("add test id ${test['id']}", "Add ${test['name']}")
                  : null,
            ),
          ],
        ]),
    ],
  );

  Widget _medicineInfoSection() => _section('Medicine information', [
    for (final med in medicineInfo) ...[
      _MedicineInfoTile(med: med),
      const SizedBox(height: 10),
    ],
    Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4E0),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFF3D19C)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.receipt_long_rounded, color: Color(0xFFB7791F), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'You can’t order medicine from the assistant without a valid prescription. Upload your prescription so a pharmacist can verify it.',
              style: TextStyle(
                color: Color(0xFF7A4E0B),
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    ),
    const SizedBox(height: 10),
    OutlinedButton.icon(
      onPressed: () => Navigator.of(context).pushNamed('/upload-prescription'),
      icon: const Icon(Icons.upload_file_rounded),
      label: const Text('Upload prescription'),
    ),
  ]);

  Widget _labVoiceSection() {
    final options = (widget.message.actions['lab_options'] as List? ?? const []).whereType<Map>().toList();
    final stage = widget.message.actions['lab_stage'];
    if (stage == 'slot') {
      const days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
      final slots = <LabSlot>[];
      for (final option in options) {
        final day = days.indexOf('${option['day_of_week']}'.toLowerCase()) + 1;
        final id = option['id'];
        final time = option['start_time'];
        if (day > 0 && id is int && time is String && RegExp(r'^([01]\d|2[0-3]):[0-5]\d').hasMatch(time)) {
          slots.add(LabSlot(id, day, time));
        }
      }
      final day = _labVoiceDay ?? (widget.message.actions['lab_selected_day'] as int?);
      return _section('Weekly lab schedule', [
        LabWeeklyChoices(
          slots: slots,
          selectedWeekday: day,
          selectedSlot: null,
          enabled: active,
          compact: true,
          onWeekdaySelected: (value) {
            setState(() => _labVoiceDay = value);
            widget.onSelection(labWeekday(value), labWeekday(value));
          },
          onSlotSelected: (slot) => widget.onSelection(
            'lab slot id ${slot.id}',
            '${labWeekday(slot.dayOfWeek)} · ${labScheduleTime(slot.startTime)}',
          ),
        ),
        OutlinedButton(onPressed: active ? () => widget.onSay('cancel lab selection') : null,
          child: const Text('Cancel selection')),
      ]);
    }
    return _section('Lab booking', [
      for (final option in options)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton(
            onPressed: active ? () => widget.onSelection("${option['command']}", "${option['label']}") : null,
            child: Text('${option['label']}', textAlign: TextAlign.center),
          ),
        ),
      if (widget.message.actions['lab_stage'] == 'address')
        const Text('Type or say your collection address.'),
      OutlinedButton(onPressed: active ? () => widget.onSay('cancel lab selection') : null,
        child: const Text('Cancel selection')),
    ]);
  }

  Widget _doctorPaymentSection() {
    final a = widget.message.actions;
    final selected = a['payment_choice'];
    final review = a['doctor_payment_stage'] == 'confirm';
    Widget method(String key, String label, String subtitle, IconData icon) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PaymentMethodCard(
        selected: selected == key,
        title: label,
        subtitle: subtitle,
        icon: icon,
        onTap: active ? () => widget.onSay(label == 'Pay at consultation' ? 'pay later' : label) : null,
      ),
    );
    return _section('Consultation payment', [
      Text('${a['doctor_name'] ?? ''}', style: const TextStyle(color: navy, fontSize: 17, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text("${a['day']} · ${a['time']} · ${a['mode']}", style: const TextStyle(color: muted)),
      const SizedBox(height: 12),
      Text("Consultation fee: ৳${a['fee']}", style: const TextStyle(color: green, fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      if (!review) ...[
        method('pay_later', 'Pay at consultation', 'Arrange payment with the clinic', Icons.payments_outlined),
        method('bkash', 'bKash', 'Mobile wallet preference', Icons.account_balance_wallet_outlined),
        method('nagad', 'Nagad', 'Mobile wallet preference', Icons.account_balance_wallet_outlined),
        method('rocket', 'Rocket', 'Mobile wallet preference', Icons.account_balance_wallet_outlined),
        method('card', 'Card', 'Visa / Mastercard preference', Icons.credit_card_outlined),
      ] else ...[
        Text('Selected method: ${const {'pay_later': 'Pay at consultation', 'bkash': 'bKash', 'nagad': 'Nagad', 'rocket': 'Rocket', 'card': 'Card'}[selected] ?? ''}',
          style: const TextStyle(color: navy, fontWeight: FontWeight.w700)),
        TextButton(onPressed: active ? () => widget.onSay('change payment') : null, child: const Text('Change payment method')),
      ],
      const Text('Online payment is not collected in CareLink. The clinic will confirm your appointment.', style: TextStyle(color: muted, fontSize: 12)),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: active && review ? () => widget.onSay('confirm payment') : null,
        child: const Text('Confirm payment & booking', textAlign: TextAlign.center),
      ),
      OutlinedButton(onPressed: active ? () => widget.onSay('change schedule') : null, child: const Text('Change schedule')),
      TextButton(onPressed: active ? () => widget.onSay('cancel') : null, child: const Text('Cancel')),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final offer = widget.message.actions['offer_doctors'];
    final base = Theme.of(context);
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );
    return Theme(
      data: base.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape: shape,
            minimumSize: const Size(0, 44),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            shape: shape,
            minimumSize: const Size(0, 44),
          ),
        ),
        chipTheme: base.chipTheme.copyWith(shape: shape),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (profileDoctor != null) _doctorProfileSection(),
          if (matchIds.isNotEmpty) _matchesSection(),
          if (specialtyOptions.isNotEmpty) _specialtySection(),
          if (labTests.isNotEmpty) _labTestsSection(),
          if (widget.message.actions['lab_stage'] != null) _labVoiceSection(),
          if (widget.message.actions['medicine_review'] == true)
            _section('Medicine cart selection', [
              FilledButton(onPressed: active ? () => widget.onSay('confirm') : null, child: const Text('Confirm & add to medicine cart')),
              OutlinedButton(onPressed: active ? () => widget.onSay('cancel') : null, child: const Text('Cancel')),
            ]),
          if (medicineInfo.isNotEmpty) _medicineInfoSection(),
          if (medicines.isNotEmpty) _medSection(),
          if (tests.isNotEmpty) _labSection(),
          if (offer is String)
            _section('Would you like to see $offer specialists?', [
              Wrap(
                spacing: 8,
                children: [
                  FilledButton(
                    onPressed: active && !_doctorAnswered
                        ? () {
                            setState(() => _doctorAnswered = true);
                            widget.onSay('Yes');
                          }
                        : null,
                    child: const Text('Yes, show doctors'),
                  ),
                  OutlinedButton(
                    onPressed: active && !_doctorAnswered
                        ? () {
                            setState(() => _doctorAnswered = true);
                            widget.onSay('No');
                          }
                        : null,
                    child: const Text('Not now'),
                  ),
                ],
              ),
            ]),
          if (specialist.isNotEmpty) _doctorSection(),
          if (scheduleDoctor != null) _scheduleSection(),
          if (widget.message.actions['doctor_payment_stage'] != null) _doctorPaymentSection(),
          if (widget.message.actions['selected_slot'] is int &&
              widget.message.actions['doctor_payment_stage'] == null)
            _section('Appointment selection', [
              FilledButton(
                onPressed: active
                    ? () => widget.onSay('book appointment')
                    : null,
                child: const Text('Confirm booking & proceed to payment'),
              ),
              OutlinedButton(
                onPressed: active
                    ? () => widget.onSay('change schedule')
                    : null,
                child: const Text('Change schedule'),
              ),
            ]),
        ],
      ),
    );
  }
}

/// Uses the existing lab availability/cart endpoints; the AI never sees the address.
class _LabScheduleCard extends StatefulWidget {
  const _LabScheduleCard({
    super.key,
    required this.testId,
    required this.name,
    required this.enabled,
    required this.onBusy,
    required this.onResult,
  });
  final int testId;
  final String name;
  final bool enabled;
  final ValueChanged<bool> onBusy;
  final ChatResultCallback onResult;
  @override
  State<_LabScheduleCard> createState() => _LabScheduleCardState();
}

class _LabScheduleCardState extends State<_LabScheduleCard> {
  late Future<List<LabOffering>> _offerings;
  Future<List<LabSlot>>? _slots;
  LabOffering? _offering;
  LabSlot? _slot;
  int? _weekday;
  String? _method = 'center';
  final _address = TextEditingController();
  bool _added = false, _saving = false;
  bool get active => widget.enabled && !_saving && !_added;
  @override
  void initState() {
    super.initState();
    _offerings = LabApiService.offerings(widget.testId);
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (!active || _offering == null || _slot == null || _method == null)
      return;
    if (_method == 'home' && _address.text.trim().isEmpty) return;
    final offering = _offering!, slot = _slot!, method = _method!;
    setState(() => _saving = true);
    widget.onBusy(true);
    try {
      final added = await LabCartService.add(
        weeklySlotId: slot.id,
        dayOfWeek: slot.dayOfWeek,
        startTime: slot.startTime,
        method: method,
        address: method == 'home' ? _address.text.trim() : '',
      );
      if (!mounted) return;
      setState(() => _added = true);
      final fee = (offering.fee + (method == 'home' ? offering.homeFee : 0))
          .toStringAsFixed(2);
      widget.onResult(
        'Added ${widget.name} to your lab cart for ${labConfirmedWhen(context, added.startsAt)}.',
        ChatReceipt.labCart(
          test: widget.name,
          center: offering.center.name,
          schedule: labConfirmedWhen(context, added.startsAt),
          home: method == 'home',
          fee: fee,
        ),
      );
    } catch (_) {
      widget.onResult(
        'Could not confirm adding ${widget.name}. Please check your lab cart and refresh the schedule before trying again.',
      );
      if (mounted)
        setState(() {
          _slot = null;
          _weekday = null;
          _method = 'center';
          _slots = LabApiService.slots(offering.id);
        });
    } finally {
      if (mounted) setState(() => _saving = false);
      widget.onBusy(false);
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: const Color(0xFFF3FAF7),
      border: Border.all(color: cardBorder),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          widget.name,
          style: const TextStyle(color: navy, fontWeight: FontWeight.bold),
        ),
        if (_added)
          const Text('Added to lab cart', style: TextStyle(color: green))
        else ...[
          LabOfferingSelector(
            offeringFuture: _offerings,
            selectedOffering: _offering,
            enabled: active,
            onRetry: () => setState(() {
              _offering = null; _slot = null; _weekday = null; _method = 'center';
              _offerings = LabApiService.offerings(widget.testId);
            }),
            onSelect: (o) => setState(() {
              _offering = o; _slot = null; _weekday = null; _method = 'center';
              _slots = LabApiService.slots(o.id);
            }),
          ),
          if (_offering != null) ...[
            const SizedBox(height: 12),
            LabSlotPicker(
              slotsFuture: _slots,
              selectedWeekday: _weekday,
              selectedSlot: _slot,
              enabled: active,
              compact: false,
              onRetry: () => setState(() {
                _weekday = null;
                _slot = null;
                _method = 'center';
                _slots = LabApiService.slots(_offering!.id);
              }),
              onWeekdaySelected: (day) => setState(() {
                _weekday = day;
                _slot = null;
                _method = 'center';
              }),
              onSlotSelected: (slot) => setState(() {
                _slot = slot;
                _method = 'center';
              }),
            ),
          ],
          if (_slot != null) ...[
            const Text('Collection Method', style: TextStyle(fontWeight: FontWeight.bold, color: navy)),
            LabCollectionSelector(
              collectionMethod: _method ?? 'center',
              offering: _offering,
              addressController: _address,
              enabled: active,
              onChanged: (value) => setState(() => _method = value),
              onAddressChanged: (_) => setState(() {}),
            ),
            if (_method != null) ...[
              Text(
                'Total: ৳${(_offering!.fee + (_method == 'home' ? _offering!.homeFee : 0)).toStringAsFixed(2)}',
              ),
              FilledButton(
                onPressed:
                    active &&
                        (_method != 'home' || _address.text.trim().isNotEmpty)
                    ? _add
                    : null,
                child: const Text('Confirm & add to lab cart'),
              ),
            ],
          ],
        ],
      ],
    ),
  );
}

class _InfoChip extends StatelessWidget {
  const _InfoChip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: mint,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: green),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: navy,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

String _shortTime(String value) {
  final parts = value.split(':');
  final hour = int.tryParse(parts.first) ?? 0;
  final minute = parts.length > 1 ? parts[1] : '00';
  return '${hour % 12 == 0 ? 12 : hour % 12}:$minute ${hour >= 12 ? 'PM' : 'AM'}';
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge(this.number);
  final int number;
  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: green, shape: BoxShape.circle),
    child: Text(
      '$number',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _ListCard extends StatelessWidget {
  const _ListCard({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xE5EAF9F1),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFFE2EEE9)),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      splashColor: mint,
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    ),
  );
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.caption,
    this.onTap,
  });
  final IconData icon;
  final String title, detail, caption;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _ListCard(
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: mint,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: green, size: 20),
        ),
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
                  fontSize: 14,
                ),
              ),
              if (detail.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(detail, style: const TextStyle(color: navy, fontSize: 12.5)),
              ],
              if (caption.isNotEmpty)
                Text(caption, style: const TextStyle(color: muted, fontSize: 11.5)),
            ],
          ),
        ),
        if (onTap != null)
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: mint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.chevron_right_rounded, color: green, size: 20),
          ),
      ],
    ),
  );
}

class _DoctorRow extends StatelessWidget {
  const _DoctorRow({required this.number, required this.doctor, this.onTap});
  final int number;
  final Doctor doctor;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => _ListCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                DoctorAvatar(doctor: doctor, size: 50),
                Positioned(left: -6, top: -6, child: _NumberBadge(number)),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doctor.fullName,
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    doctor.specialty,
                    style: const TextStyle(
                      color: green,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined, size: 13, color: muted),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          doctor.hospital,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: muted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Pill(icon: Icons.star_rounded, iconColor: const Color(0xFFF5A524),
              label: doctor.rating == null ? 'New' : '${doctor.rating} (${doctor.ratingCount})'),
            _Pill(icon: Icons.payments_outlined, iconColor: green,
              label: '৳${doctor.consultationFee.toStringAsFixed(0)}'),
          ],
        ),
        if (onTap != null) ...[
          const SizedBox(height: 10),
          FilledButton(onPressed: onTap, child: const Text('View schedules')),
        ],
      ],
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.iconColor, required this.label});
  final IconData icon;
  final Color iconColor;
  final String label;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFF4FAF7),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE2EEE9)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            color: navy,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    ),
  );
}

class _MedicineInfoTile extends StatelessWidget {
  const _MedicineInfoTile({required this.med});
  final Map<String, dynamic> med;

  @override
  Widget build(BuildContext context) {
    final image = med['image']?.toString();
    final url = image == null || image.isEmpty
        ? null
        : image.startsWith('http')
        ? image
        : '${ApiConfig.baseUrl}$image';
    final inStock = med['in_stock'] == true;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF3FAF7),
        border: Border.all(color: cardBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 64,
              height: 64,
              color: mint,
              child: url == null
                  ? const Icon(Icons.medication_rounded, color: green, size: 30)
                  : Image(
                image: CachedNetworkImage(MedicineImage.sized(url)),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.medication_rounded,
                        color: green,
                        size: 30,
                      ),
                    ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  med['name']?.toString() ?? '',
                  style: const TextStyle(
                    color: navy,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
                if ((med['generic_name']?.toString() ?? '').isNotEmpty)
                  Text(
                    med['generic_name'].toString(),
                    style: const TextStyle(color: muted, fontSize: 12.5),
                  ),
                Text(
                  [med['dosage_form'], med['manufacturer']]
                      .where((v) => v != null && v.toString().isNotEmpty)
                      .join(' • '),
                  style: const TextStyle(color: muted, fontSize: 12),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (med['price'] != null)
                      StatusPill(label: '৳${med['price']}', color: navy),
                    if (med['source'] == 'carelink')
                      StatusPill(label: inStock ? 'In stock' : 'Out of stock'),
                    if (med['requires_prescription'] == true ||
                        med['source'] != 'carelink')
                      const StatusPill(
                        label: 'Prescription needed',
                        color: Color(0xFFB7791F),
                        icon: Icons.receipt_long_rounded,
                      ),
                    if ((med['used_for']?.toString() ?? '').isNotEmpty)
                      StatusPill(
                        label: 'For ${med['used_for']}',
                        color: green,
                        icon: Icons.healing_rounded,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
