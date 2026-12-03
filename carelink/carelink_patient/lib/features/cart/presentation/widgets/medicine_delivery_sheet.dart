import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';

class MedicineDeliveryDetails {
  const MedicineDeliveryDetails(this.address, this.note);
  final String address, note;
}

Future<MedicineDeliveryDetails?> showMedicineDeliverySheet(
  BuildContext context,
) => showModalBottomSheet<MedicineDeliveryDetails>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const _MedicineDeliverySheet(),
);

class _MedicineDeliverySheet extends StatefulWidget {
  const _MedicineDeliverySheet();
  @override
  State<_MedicineDeliverySheet> createState() => _MedicineDeliverySheetState();
}

class _MedicineDeliverySheetState extends State<_MedicineDeliverySheet> {
  final _form = GlobalKey<FormState>();
  final _address = TextEditingController();
  final _note = TextEditingController();

  @override
  void dispose() {
    _address.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Delivery Details',
                style: TextStyle(
                  color: navy,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Enter the delivery address for your order request. Delivery is subject to confirmation.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _address,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Delivery address',
                  border: OutlineInputBorder(),
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a delivery address.'
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _note,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Order note (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (_form.currentState!.validate()) {
                      Navigator.of(context).pop(
                        MedicineDeliveryDetails(
                          _address.text.trim(),
                          _note.text.trim(),
                        ),
                      );
                    }
                  },
                  child: const Text('Continue to Payment'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
