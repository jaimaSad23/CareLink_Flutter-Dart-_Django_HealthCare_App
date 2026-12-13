import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../cart/data/lab_cart_service.dart';
import '../../../cart/presentation/widgets/cart_icon.dart';
import '../../data/lab_api_service.dart';
import '../../domain/lab_models.dart';
import '../widgets/lab_panel.dart';
import '../widgets/lab_heading.dart';
import '../widgets/lab_test_summary.dart';
import '../widgets/lab_offering_selector.dart';
import '../widgets/lab_slot_picker.dart';
import '../utils/lab_formatters.dart';
import '../widgets/lab_collection_selector.dart';
import '../widgets/lab_preparation_card.dart';
import '../widgets/lab_booking_bottom_bar.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class LabTestDetailsPage extends StatefulWidget {
  const LabTestDetailsPage({super.key, required this.test});
  final LabTest test;
  @override
  State<LabTestDetailsPage> createState() => _LabTestDetailsPageState();
}

class _LabTestDetailsPageState extends State<LabTestDetailsPage> {
  late Future<List<LabOffering>> offeringFuture;
  Future<List<LabSlot>>? slotsFuture;
  LabOffering? offering;
  LabSlot? selectedSlot;
  int? selectedWeekday;
  String collectionMethod = 'center';
  final addressController = TextEditingController();
  bool isAdding = false;
  @override
  void initState() {
    super.initState();
    offeringFuture = LabApiService.offerings(widget.test.id);
  }

  @override
  void dispose() {
    addressController.dispose();
    super.dispose();
  }

  void selectOffering(LabOffering option) {
    if (isAdding) return;
    setState(() {
      offering = option;
      selectedSlot = null;
      selectedWeekday = null;
      collectionMethod = 'center';
      slotsFuture = LabApiService.slots(option.id);
    });
  }

  void reload() {
    if (isAdding) return;
    setState(() {
      offeringFuture = LabApiService.offerings(widget.test.id);
      offering = null;
      slotsFuture = null;
      selectedSlot = null;
      selectedWeekday = null;
      collectionMethod = 'center';
    });
  }

  double get amount => offering == null
      ? widget.test.minFee
      : offering!.fee + (collectionMethod == 'home' ? offering!.homeFee : 0);
  Future<void> addToCart() async {
    final currentOffering = offering;
    final slot = selectedSlot;
    if (currentOffering == null || slot == null || isAdding) return;
    if (collectionMethod == 'home' && addressController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a collection address.')),
      );
      return;
    }
    setState(() => isAdding = true);
    try {
      final added = await LabCartService.add(
        weeklySlotId: slot.id,
        dayOfWeek: slot.dayOfWeek,
        startTime: slot.startTime,
        method: collectionMethod,
        address: collectionMethod == 'home'
            ? addressController.text.trim()
            : '',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.test.name} added to Lab Cart · ${labConfirmedWhen(context, added.startsAt)}')),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
        setState(() {
          slotsFuture = LabApiService.slots(currentOffering.id);
          selectedSlot = null;
          selectedWeekday = null;
        });
      }
    } finally {
      if (mounted) setState(() => isAdding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: navy,
        title: const Text(
          'Test Details',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        scrolledUnderElevation: 0,
        actions: const [CartIcon()],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              children: [
                LabTestSummary(
                  test: widget.test,
                  amount: amount,
                  isSample: offering?.center.isSample ?? true,
                ),
                const LabHeading(
                  'Choose Diagnostic Center',
                  Icons.local_hospital_outlined,
                ),
                LabOfferingSelector(
                  offeringFuture: offeringFuture,
                  selectedOffering: offering,
                  enabled: !isAdding,
                  onSelect: selectOffering,
                  onRetry: reload,
                ),
                const LabHeading(
                  'Weekly Schedule',
                  Icons.calendar_month_outlined,
                ),
                if (offering == null)
                  const LabPanel(
                    child: Text('Select a diagnostic center first.'),
                  )
                else
                  LabSlotPicker(
                    slotsFuture: slotsFuture,
                    selectedWeekday: selectedWeekday,
                    selectedSlot: selectedSlot,
                    enabled: !isAdding,
                    onRetry: () => selectOffering(offering!),
                    onWeekdaySelected: (day) {
                      if (isAdding) return;
                      setState(() {
                        selectedWeekday = day;
                        selectedSlot = null;
                      });
                    },
                    onSlotSelected: (slot) {
                      if (isAdding) return;
                      setState(() => selectedSlot = slot);
                    },
                  ),
                const LabHeading('Collection Method', Icons.home_work_outlined),
                LabCollectionSelector(
                  collectionMethod: collectionMethod,
                  offering: offering,
                  addressController: addressController,
                  enabled: !isAdding,
                  onChanged: (method) {
                    if (isAdding) return;
                    setState(() => collectionMethod = method);
                  },
                ),
                const LabHeading('Preparation', Icons.description_outlined),
                LabPreparationCard(test: widget.test),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: LabBookingBottomBar(
        amount: amount,
        hasOffering: offering != null,
        canAdd: selectedSlot != null && !isAdding,
        isAdding: isAdding,
        onAdd: addToCart,
      ),
    );
  }
}
