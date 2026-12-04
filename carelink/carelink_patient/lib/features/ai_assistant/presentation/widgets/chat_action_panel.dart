import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../cart/data/medicine_cart_service.dart';
import '../../../cart/data/lab_cart_service.dart';
import '../../../doctors/data/doctor_api_service.dart';
import '../../../doctors/domain/doctor.dart';
import '../../../doctors/data/doctor_slot_service.dart';
import '../../../doctors/domain/doctor_slot.dart';
import 'prescription_card.dart';
import '../../../labs/data/lab_api_service.dart';
import '../../../medicines/data/medicine_api_service.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../labs/domain/lab_models.dart';
import '../../domain/chat_message.dart';

/// Actions are driven by validated server metadata, not parsed AI prose.
class ChatActionPanel extends StatefulWidget {
  const ChatActionPanel({super.key, required this.message, required this.enabled,
    required this.onSay, required this.onBusy, required this.onResult});
  final ChatMessage message;
  final bool enabled;
  final ValueChanged<String> onSay, onResult;
  final ValueChanged<bool> onBusy;
  @override
  State<ChatActionPanel> createState() => _ChatActionPanelState();
}

class _ChatActionPanelState extends State<ChatActionPanel> with AutomaticKeepAliveClientMixin {
  final Set<int> _medSelected = {}, _medAttempted = {}, _testSelected = {};
  final Map<int, int> _qty = {};
  bool _working = false, _showLabs = false, _doctorAnswered = false;
  Future<List<Doctor>>? _doctorFuture;
  Future<List<DoctorSlot>>? _slotFuture;
  @override bool get wantKeepAlive => true;
  List<MedicineItem> get medicines => widget.message.medicines ?? [];
  List<Map<String,dynamic>> get tests {
    final raw = widget.message.actions['tests'];
    return raw is List ? raw.whereType<Map>().map((m) => Map<String,dynamic>.from(m)).toList() : [];
  }
  String get specialist => widget.message.actions['show_doctors']?.toString() ?? '';
  int? get scheduleDoctor => widget.message.actions['show_slots'] is int ? widget.message.actions['show_slots'] as int : null;
  bool get active => widget.enabled && !_working;

  @override
  void initState() {
    super.initState();
    for (var i = 0; i < medicines.length; i++) {
      final n = medicines[i].cartQuantity;
      if (n != null && n >= 1 && n <= 10) _qty[i] = n;
    }
    if (specialist.isNotEmpty) _doctorFuture = _loadDoctors();
    if (scheduleDoctor != null) _slotFuture = DoctorSlotService.getAvailableSlots(scheduleDoctor!);
  }
  Future<List<Doctor>> _loadDoctors() async {
    final rows = (await DoctorApiService.getDoctors()).where((d) =>
      d.isActive && d.specialty.trim().toLowerCase() == specialist.trim().toLowerCase()).toList();
    final rawIds = widget.message.actions['doctor_ids'];
    if (rawIds is List) {
      final ids = rawIds.whereType<int>().toList();
      rows.retainWhere((d) => ids.contains(d.id));
      rows.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
      return rows;
    }
    rows.sort((a,b) {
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
    final indexes = _medSelected.where((i) => !_medAttempted.contains(i)).toList();
    if (indexes.any((i) => medicines[i].inStock && medicines[i].medicineId != null && _qty[i] == null)) return;
    _busy(true);
    final added = <String>[], unavailable = <String>[], unmatched = <String>[], failed = <String>[];
    try {
      for (final i in indexes) {
        final med = medicines[i];
        // Do not automatically retry writes: a timed-out request may already have succeeded.
        _medAttempted.add(i);
        if (med.medicineId == null) { unmatched.add(med.name); continue; }
        if (!med.inStock) { unavailable.add(med.name); continue; }
        try {
          final current = await MedicineApiService().getMedicineById(med.medicineId!);
          if (!current.inStock) { unavailable.add(med.name); continue; }
          if (current.name.toLowerCase().replaceAll(RegExp(r'\s+'), '') != med.name.toLowerCase().replaceAll(RegExp(r'\s+'), '')) {
            unmatched.add(med.name); continue;
          }
          await MedicineCartService.add(med.medicineId!, _qty[i]!);
          added.add('${med.name} (${_qty[i]} catalogue unit(s))');
        } on ApiException catch (e) {
          if (e.message.toLowerCase().contains('unavailable')) { unavailable.add(med.name); }
          else { failed.add(med.name); }
        } catch (_) {
          failed.add(med.name);
        }
      }
      final lines = <String>[
        if (added.isNotEmpty) 'Added to medicine cart:\n• ${added.join('\n• ')}',
        if (unavailable.isNotEmpty) 'Out of stock / unavailable:\n• ${unavailable.join('\n• ')}',
        if (unmatched.isNotEmpty) 'No exact catalogue match; not added:\n• ${unmatched.join('\n• ')}',
        if (failed.isNotEmpty) 'Could not confirm these additions (stock, cart limit or connection may have changed). Review the cart before retrying:\n• ${failed.join('\n• ')}',
        'Review the cart and pharmacist instructions before checkout. Prescription-only medicines still require approval.',
      ];
      widget.onResult(lines.join('\n\n'));
    } finally {
      _busy(false);
      if (mounted) setState(() => _medSelected.clear());
    }
  }
  Widget _section(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.fromLTRB(6, 4, 6, 10), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: mintSurface, borderRadius: BorderRadius.circular(16), border: Border.all(color: cardBorder)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title, style: const TextStyle(color: navy, fontSize: 16, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8), ...children,
    ]),
  );
  Widget _medSection() => _section('Medicines on your prescription', [
    const Text('Verify the extracted instructions with a pharmacist. Choose catalogue sale units, not doses.', style: TextStyle(color: muted, fontSize: 12)),
    CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading,
      title: const Text('Select all medicines'),
      value: medicines.asMap().keys.where((i) => !_medAttempted.contains(i)).every(_medSelected.contains) && _medSelected.isNotEmpty,
      onChanged: active ? (v) => setState(() {
        _medSelected.clear();
        if (v == true) _medSelected.addAll(medicines.asMap().keys.where((i) => !_medAttempted.contains(i)));
      }) : null),
    for (var i = 0; i < medicines.length; i++) ...[
      PrescriptionMedicineCard(medicine: medicines[i], selected: _medSelected.contains(i),
        onSelected: active && !_medAttempted.contains(i) ? (v) => setState(() { if (v == true) { _medSelected.add(i); } else { _medSelected.remove(i); } }) : null),
      Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 6), child: Text(
        medicines[i].medicineId == null ? 'Not matched in CareLink catalogue' : medicines[i].inStock ? 'Available when analyzed' : 'Out of stock when analyzed',
        style: TextStyle(color: medicines[i].inStock ? green : muted, fontSize: 12))),
      if (medicines[i].medicineId != null && medicines[i].inStock && !_medAttempted.contains(i)) ...[
        Text('Catalogue unit: ${medicines[i].dosageForm}', style: const TextStyle(fontSize: 12, color: muted)),
        DropdownButton<int>(
          isExpanded: true, value: _qty[i], hint: const Text('Confirm cart quantity'),
          items: List.generate(10, (n) => DropdownMenuItem(value: n+1, child: Text('${n+1} catalogue unit(s)'))),
          onChanged: active ? (v) { if (v != null) setState(() => _qty[i] = v); } : null,
        ),
      ],
      if (_medAttempted.contains(i)) const Text('Processed. Review your cart or the reply below.', style: TextStyle(fontSize: 12, color: muted)),
    ],
    FilledButton.icon(
      onPressed: active && _medSelected.isNotEmpty ? () {
        if (_medSelected.any((i) => medicines[i].medicineId != null && medicines[i].inStock && _qty[i] == null)) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Confirm the quantity of each selected available medicine first.')));
          return;
        }
        _addMedicines();
      } : null,
      icon: const Icon(Icons.shopping_cart_outlined), label: const Text('Add to medicine cart')),
  ]);
  Widget _labSection() => _section('Tests ordered on your prescription', [
    const Text('Select the tests you want to schedule. Only tests matched to the CareLink catalogue can be booked.', style: TextStyle(color: muted, fontSize: 12)),
    for (var i = 0; i < tests.length; i++)
      CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading,
        title: Text(tests[i]['name'].toString()),
        subtitle: tests[i]['test_id'] == null ? const Text('No exact catalogue match') : null,
        value: _testSelected.contains(i),
        onChanged: active && !_showLabs && tests[i]['test_id'] is int ? (v) => setState(() { if(v == true) { _testSelected.add(i); } else { _testSelected.remove(i); } }) : null),
    if (!_showLabs) FilledButton.icon(onPressed: active && _testSelected.isNotEmpty ? () => setState(() => _showLabs = true) : null,
      icon: const Icon(Icons.science_outlined), label: const Text('Add to lab cart')),
    if (_showLabs) ...[
      const Text('Choose a diagnostic center, an available schedule and your collection method for each selected test.', style: TextStyle(color: navy)),
      for (final i in _testSelected) Padding(padding: const EdgeInsets.only(top: 10), child: _LabScheduleCard(
        key: ValueKey('test-$i'), testId: tests[i]['test_id'] as int, name: tests[i]['name'].toString(),
        enabled: active, onBusy: _busy, onResult: widget.onResult,
      )),
    ],
  ]);
  Widget _doctorSection() => _section('Doctors • $specialist', [
    FutureBuilder<List<Doctor>>(future: _doctorFuture, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
      if (snap.hasError) return TextButton(onPressed: active ? () => setState(() => _doctorFuture = _loadDoctors()) : null, child: const Text('Could not load doctors. Retry'));
      final doctors = snap.data ?? [];
      if (doctors.isEmpty) return const Text('No active doctors in this specialty are listed. Please consult an appropriate clinician.');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final d in doctors) Padding(padding: const EdgeInsets.only(bottom: 8), child: OutlinedButton(
          onPressed: active ? () => widget.onSay('doctor id ${d.id}') : null,
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.all(12), alignment: Alignment.centerLeft),
          child: Text('${widget.message.actions['doctor_ids'] is List ? (widget.message.actions['doctor_ids'] as List).indexOf(d.id) + 1 : doctors.indexOf(d) + 1}. ${d.fullName}\n${d.hospital}\n${d.rating == null ? 'Not rated' : '★ ${d.rating} (${d.ratingCount})'} • ৳${d.consultationFee.toStringAsFixed(2)}\nView schedule & book', style: const TextStyle(color: navy)),
        )),
      ]);
    }),
  ]);
  Widget _scheduleSection() => _section('Available consultation schedules', [
    FutureBuilder<List<DoctorSlot>>(future: _slotFuture, builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
      if (snap.hasError) return TextButton(onPressed: active ? () => setState(() => _slotFuture = DoctorSlotService.getAvailableSlots(scheduleDoctor!)) : null, child: const Text('Could not load schedules. Retry'));
      final ids = (widget.message.actions['slot_ids'] as List?)?.whereType<int>().toList() ?? <int>[];
      final slots = (snap.data ?? <DoctorSlot>[]).where((s) => ids.contains(s.id)).toList();
      slots.sort((a,b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
      if (slots.isEmpty) return const Text('No listed schedules remain available. Ask to see the doctor list again.');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final slot in slots) OutlinedButton(
          onPressed: active ? () => widget.onSay('slot id ${slot.id}') : null,
          child: Text('${ids.indexOf(slot.id)+1}. ${slot.dayOfWeek} · ${slot.startTime}\n${slot.consultationType == 'video' ? 'Video consultation' : 'Visit doctor'}')),
      ]);
    }),
  ]);
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final offer = widget.message.actions['offer_doctors'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (medicines.isNotEmpty) _medSection(),
      if (tests.isNotEmpty) _labSection(),
      if (offer is String) _section('Would you like to see $offer specialists?', [
        Wrap(spacing: 8, children: [
          FilledButton(onPressed: active && !_doctorAnswered ? () { setState(() => _doctorAnswered = true); widget.onSay('Yes'); } : null, child: const Text('Yes, show doctors')),
          OutlinedButton(onPressed: active && !_doctorAnswered ? () { setState(() => _doctorAnswered = true); widget.onSay('No'); } : null, child: const Text('Not now')),
        ]),
      ]),
      if (specialist.isNotEmpty) _doctorSection(),
      if (scheduleDoctor != null) _scheduleSection(),
      if (widget.message.actions['selected_slot'] is int && widget.message.actions['open_booking'] != true)
        _section('Appointment selection', [
          FilledButton(onPressed: active ? () => widget.onSay('book appointment') : null, child: const Text('Book appointment')),
          OutlinedButton(onPressed: active ? () => widget.onSay('change schedule') : null, child: const Text('Change schedule')),
        ]),
    ]);
  }
}

/// Uses the existing lab availability/cart endpoints; the AI never sees the address.
class _LabScheduleCard extends StatefulWidget {
  const _LabScheduleCard({super.key, required this.testId, required this.name,
    required this.enabled, required this.onBusy, required this.onResult});
  final int testId;
  final String name;
  final bool enabled;
  final ValueChanged<bool> onBusy;
  final ValueChanged<String> onResult;
  @override State<_LabScheduleCard> createState() => _LabScheduleCardState();
}
class _LabScheduleCardState extends State<_LabScheduleCard> {
  late Future<List<LabOffering>> _offerings;
  Future<List<LabSlot>>? _slots;
  LabOffering? _offering;
  LabSlot? _slot;
  String? _method;
  final _address = TextEditingController();
  bool _added = false, _saving = false;
  int? get scheduleDoctor => widget.message.actions['show_slots'] is int ? widget.message.actions['show_slots'] as int : null;
  bool get active => widget.enabled && !_saving && !_added;
  @override void initState() { super.initState(); _offerings = LabApiService.offerings(widget.testId); }
  @override void dispose() { _address.dispose(); super.dispose(); }
  String _time(LabSlot s) {
    final dhaka = s.startsAt.toUtc().add(const Duration(hours: 6));
    final local = DateTime(dhaka.year, dhaka.month, dhaka.day, dhaka.hour, dhaka.minute);
    return '${MaterialLocalizations.of(context).formatMediumDate(local)} • ${TimeOfDay.fromDateTime(local).format(context)} (BD)';
  }
  Future<void> _add() async {
    if (!active || _offering == null || _slot == null || _method == null) return;
    if (_method == 'home' && _address.text.trim().isEmpty) return;
    final offering = _offering!, slot = _slot!, method = _method!;
    setState(() => _saving = true); widget.onBusy(true);
    try {
      await LabCartService.add(weeklySlotId: slot.id, expectedStartsAt: slot.startsAt, method: method, address: method == 'home' ? _address.text.trim() : '');
      if (!mounted) return;
      setState(() => _added = true);
      widget.onResult('✓ Added to lab cart: ${widget.name}\nCenter: ${offering.center.name}\nSchedule: ${_time(slot)}\nCollection: ${method == 'home' ? 'Home sample collection' : 'Visit diagnostic center'}\nFee: ৳${(offering.fee + (method == 'home' ? offering.homeFee : 0)).toStringAsFixed(2)}\nReview the lab cart to complete booking.');
    } catch (_) {
      widget.onResult('Could not confirm adding ${widget.name}. Please check your lab cart and refresh the schedule before trying again.');
      if (mounted) setState(() { _slot = null; _slots = LabApiService.slots(offering.id); });
    } finally { if (mounted) setState(() => _saving = false); widget.onBusy(false); }
  }
  @override Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(widget.name, style: const TextStyle(color: navy, fontWeight: FontWeight.bold)),
      if (_added) const Text('Added to lab cart', style: TextStyle(color: green)) else ...[
        FutureBuilder<List<LabOffering>>(future: _offerings, builder: (context,snap) {
          if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snap.hasError) return TextButton(onPressed: active ? () => setState(() => _offerings = LabApiService.offerings(widget.testId)) : null, child: const Text('Retry centers'));
          final rows = snap.data ?? [];
          if (rows.isEmpty) return const Text('No diagnostic centers available.');
          return DropdownButton<LabOffering>(isExpanded: true, value: _offering, hint: const Text('Choose diagnostic center'),
            items: rows.map((o) => DropdownMenuItem(value: o, child: Text('${o.center.name} • ৳${o.fee}', overflow: TextOverflow.ellipsis))).toList(),
            onChanged: active ? (o) { if (o != null) setState(() { _offering = o; _slot = null; _method = null; _slots = LabApiService.slots(o.id); }); } : null);
        }),
        if (_offering != null) FutureBuilder<List<LabSlot>>(future: _slots, builder: (context,snap) {
          if (snap.connectionState != ConnectionState.done) return const LinearProgressIndicator();
          if (snap.hasError) return TextButton(onPressed: active ? () => setState(() { _slot=null; _slots=LabApiService.slots(_offering!.id); }) : null, child: const Text('Retry schedules'));
          final rows = snap.data ?? [];
          if (rows.isEmpty) return const Text('No available schedules.');
          return DropdownButton<LabSlot>(isExpanded:true, value:_slot, hint: const Text('Choose available schedule'),
            items: rows.map((s) => DropdownMenuItem(value:s, child: Text(_time(s), overflow: TextOverflow.ellipsis))).toList(),
            onChanged: active ? (s) => setState(() => _slot=s) : null);
        }),
        if (_slot != null) ...[
          const Text('How would you like your sample collected?'),
          Wrap(spacing: 6, children: [
            ChoiceChip(label: const Text('Visit diagnostic center'), selected: _method=='center', onSelected: active ? (_) => setState(() => _method='center') : null),
            if (_offering?.homeCollection == true) ChoiceChip(label: const Text('Home collection'), selected: _method=='home', onSelected: active ? (_) => setState(() => _method='home') : null),
          ]),
          if (_method == 'home') TextField(controller: _address, enabled: active, maxLength: 250, onChanged: (_) => setState((){}), decoration: const InputDecoration(labelText: 'Collection address', hintText: 'House, road and area')),
          if (_method != null) ...[
            Text('Total: ৳${(_offering!.fee + (_method=='home' ? _offering!.homeFee : 0)).toStringAsFixed(2)}'),
            FilledButton(onPressed: active && (_method!='home' || _address.text.trim().isNotEmpty) ? _add : null, child: const Text('Confirm & add to lab cart')),
          ],
        ],
      ],
    ]),
  );
}
