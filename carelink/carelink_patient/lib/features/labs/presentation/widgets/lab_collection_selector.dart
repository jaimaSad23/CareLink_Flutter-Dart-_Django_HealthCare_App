import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import '../utils/lab_formatters.dart';

class LabCollectionSelector extends StatelessWidget {
  const LabCollectionSelector({
    super.key,
    required this.collectionMethod,
    required this.offering,
    required this.addressController,
    required this.onChanged,
    this.enabled = true,
    this.onAddressChanged,
  });

  final String collectionMethod;
  final LabOffering? offering;
  final TextEditingController addressController;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final ValueChanged<String>? onAddressChanged;

  @override
  Widget build(BuildContext context) {
    return LabPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              collectionMethod == 'center'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: green,
            ),
            title: const Text(
              'Visit Diagnostic Center',
              style: TextStyle(color: navy, fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Go to the selected center for sample collection.',
            ),
            enabled: enabled,
            onTap: enabled ? () => onChanged('center') : null,
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              collectionMethod == 'home'
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: offering?.homeCollection == true ? green : muted,
            ),
            title: const Text(
              'Home Sample Collection',
              style: TextStyle(color: navy, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              offering?.homeCollection == true
                  ? 'Collection fee: ${labMoney(offering!.homeFee)}'
                  : 'Not available for this offering.',
            ),
            enabled: enabled && offering?.homeCollection == true,
            onTap: enabled && offering?.homeCollection == true
                ? () => onChanged('home')
                : null,
          ),
          if (collectionMethod == 'home')
            TextField(
              controller: addressController,
              enabled: enabled,
              onChanged: onAddressChanged,
              maxLength: 250,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Collection address',
                hintText: 'Enter your collection address',
              ),
            ),
        ],
      ),
    );
  }
}
