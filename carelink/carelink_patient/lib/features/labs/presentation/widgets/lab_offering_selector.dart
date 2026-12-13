import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import 'lab_error.dart';
import '../utils/lab_formatters.dart';
import '../utils/lab_links.dart';

class LabOfferingSelector extends StatelessWidget {
  const LabOfferingSelector({
    super.key,
    required this.offeringFuture,
    required this.selectedOffering,
    required this.onSelect,
    required this.onRetry,
    this.enabled = true,
  });

  final Future<List<LabOffering>> offeringFuture;
  final LabOffering? selectedOffering;
  final ValueChanged<LabOffering> onSelect;
  final VoidCallback onRetry;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LabOffering>>(
      future: offeringFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return enabled ? LabError(message: snapshot.error.toString(), retry: onRetry) : const Text('Could not load diagnostic centers.');
        }
        final options = snapshot.data!;
        if (options.isEmpty) {
          return const LabPanel(
            child: Text('No centers currently offer this test.'),
          );
        }
        return Column(
          children: [
            for (final option in options)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: LabPanel(
                  child: Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: enabled ? () => onSelect(option) : null,
                          child: Row(
                            children: [
                              Icon(
                                selectedOffering?.id == option.id
                                    ? Icons.radio_button_checked
                                    : Icons.radio_button_unchecked,
                                color: selectedOffering?.id == option.id
                                    ? green
                                    : muted,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      option.center.name,
                                      style: const TextStyle(
                                        color: navy,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      option.center.address,
                                      style: const TextStyle(
                                        color: muted,
                                        fontSize: 12,
                                      ),
                                    ),
                                    Text(
                                      labMoney(option.fee),
                                      style: const TextStyle(
                                        color: green,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: enabled ? () => openCenterMap(context, option.center) : null,
                        tooltip: 'See Map',
                        icon: const Icon(
                          Icons.location_on_outlined,
                          color: green,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
