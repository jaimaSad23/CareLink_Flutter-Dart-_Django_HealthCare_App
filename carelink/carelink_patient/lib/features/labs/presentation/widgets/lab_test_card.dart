import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import 'lab_panel.dart';
import '../utils/lab_formatters.dart';
import '../utils/lab_category_icons.dart';

class LabTestCard extends StatelessWidget {
  const LabTestCard({super.key, required this.test, required this.onSelect});

  final LabTest test;
  final VoidCallback onSelect;

  String? get _art {
    final name = test.name.toLowerCase();
    if (name.contains('hba1c')) return 'hba1c';
    if (name.contains('complete blood count') || name.contains('cbc')) return 'cbc';
    if (name.contains('glucose') || name.contains('fasting blood sugar')) return 'glucose';
    if (name.contains('lipid')) return 'lipid';
    if (name.contains('thyroid')) return 'thyroid';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: LabPanel(
        child: LayoutBuilder(builder: (context, constraints) {
          final label = Row(children: [
            Container(
              width: 56, height: 56,
              decoration: BoxDecoration(color: mint, borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.white)),
              child: ClipRRect(borderRadius: BorderRadius.circular(14), child: _art == null
                ? Icon(labIcon(test.category), color: green, size: 26)
                : Image.asset('assets/images/lab_art_${_art}.png', fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => Icon(labIcon(test.category), color: green, size: 26))),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(test.name, style: const TextStyle(color: navy, fontSize: 15, fontWeight: FontWeight.w800)),
              Text(test.sampleType, style: const TextStyle(color: muted, fontSize: 12.5)),
              Text('From ${labMoney(test.minFee)}', style: const TextStyle(color: green, fontWeight: FontWeight.bold)),
            ])),
          ]);
          final button = FilledButton.icon(
            onPressed: onSelect,
            style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9)),
            icon: const Icon(Icons.arrow_forward_rounded, size: 15),
            label: const Text('Select Test', style: TextStyle(fontSize: 12)),
          );
          return constraints.maxWidth < 285 || MediaQuery.textScalerOf(context).scale(14) > 18
            ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [label, const SizedBox(height: 10), button])
            : Row(children: [Expanded(child: label), const SizedBox(width: 10), button]);
        }),
      ),
    );
  }
}
