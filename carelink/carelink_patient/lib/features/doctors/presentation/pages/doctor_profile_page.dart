import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

import '../../domain/doctor.dart';
import '../../domain/doctor_slot.dart';
import '../../data/doctor_slot_service.dart';
import '../widgets/doctor_profile_summary.dart';
import '../widgets/weekly_slot_picker.dart';
import '../../../appointments/presentation/dialogs/appointment_confirmation.dart';
import '../../../appointments/presentation/pages/appointment_success.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

/// Selected doctor details, weekly-slot choices, and booking navigation.
/// The page does not write to the database directly.
class DoctorProfilePage extends StatefulWidget {
  const DoctorProfilePage({
    super.key,
    required this.doctor,
    this.returnReceipt = false,
  });
  final Doctor doctor;
  final bool returnReceipt;

  @override
  State<DoctorProfilePage> createState() => _DoctorProfilePageState();
}

class _DoctorProfilePageState extends State<DoctorProfilePage> {
  static const green = Color(0xFF07845E);
  static const navy = Color(0xFF10233B);
  List<DoctorSlot> slots = const [];
  String? selectedDay;
  String selectedMode = 'video';
  int? selectedSlotId;
  bool loading = true;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadSlots();
  }

  Future<void> loadSlots() async {
    setState(() {
      loading = true;
      errorMessage = null;
    });
    try {
      final result = await DoctorSlotService.getAvailableSlots(
        widget.doctor.id,
      );
      if (!mounted) return;
      setState(() {
        slots = result;
        reconcileSelection();
        loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        errorMessage = error.toString();
        loading = false;
      });
    }
  }

  List<DoctorSlot> matching() => slots
      .where(
        (s) => s.dayOfWeek == selectedDay && s.consultationType == selectedMode,
      )
      .toList();

  void reconcileSelection() {
    final availableDays = DoctorSlotService.weekdays
        .where((d) => slots.any((s) => s.dayOfWeek == d))
        .toList();
    if (availableDays.isEmpty) {
      selectedDay = null;
      selectedSlotId = null;
      return;
    }
    if (!availableDays.contains(selectedDay)) selectedDay = availableDays.first;
    if (matching().isEmpty) {
      selectedMode = slots
          .firstWhere((s) => s.dayOfWeek == selectedDay)
          .consultationType;
    }
    final options = matching();
    if (!options.any((s) => s.id == selectedSlotId)) {
      selectedSlotId = options.isEmpty ? null : options.first.id;
    }
  }

  void changeDay(String day) => setState(() {
    selectedDay = day;
    reconcileSelection();
  });

  void changeMode(String mode) => setState(() {
    selectedMode = mode;
    final options = matching();
    selectedSlotId = options.isEmpty ? null : options.first.id;
  });

  DoctorSlot? get selectedSlot {
    for (final slot in slots) {
      if (slot.id == selectedSlotId &&
          slot.dayOfWeek == selectedDay &&
          slot.consultationType == selectedMode)
        return slot;
    }
    return null;
  }

  Future<void> book() async {
    final slot = selectedSlot;
    if (slot == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select an available day, time and consultation mode.'),
        ),
      );
      return;
    }
    final receipt = await showAppointmentConfirmationDialog(
      context: context,
      doctor: widget.doctor,
      slot: slot,
    );
    if (!mounted || receipt == null) return;
    if (widget.returnReceipt) {
      Navigator.of(context).pop(receipt);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AppointmentSuccessPage(receipt: receipt),
      ),
    );
    if (mounted) loadSlots();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      title: const Text('Doctor Profile'),
      backgroundColor: Colors.transparent,
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DoctorProfileSummary(doctor: widget.doctor),
                  const SizedBox(height: 24),
                  const Text(
                    'About Doctor',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: navy,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.doctor.about.isEmpty
                        ? '${widget.doctor.fullName} is listed under ${widget.doctor.specialty} at ${widget.doctor.hospital}.'
                        : widget.doctor.about,
                    style: const TextStyle(height: 1.5, color: navy),
                  ),
                  const SizedBox(height: 24),
                  if (loading)
                    const Center(child: CircularProgressIndicator(color: green))
                  else if (errorMessage != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          errorMessage!,
                          style: const TextStyle(color: Colors.red),
                        ),
                        TextButton(
                          onPressed: loadSlots,
                          child: const Text('Try again'),
                        ),
                      ],
                    )
                  else
                    WeeklySlotPicker(
                      slots: slots,
                      selectedDay: selectedDay,
                      selectedMode: selectedMode,
                      selectedSlotId: selectedSlotId,
                      onDayChanged: changeDay,
                      onModeChanged: changeMode,
                      onSlotChanged: (id) =>
                          setState(() => selectedSlotId = id),
                    ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Total:', style: TextStyle(fontSize: 12)),
                      Text(
                        '৳ ${widget.doctor.consultationFee.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: navy,
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: green,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    onPressed: loading || errorMessage != null ? null : book,
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: const Text('Book Consultation'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
