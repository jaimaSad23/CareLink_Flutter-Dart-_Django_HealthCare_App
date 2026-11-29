import 'package:flutter/material.dart';
import '../../../../core/theme/carelink_colors.dart';

/// Sample values, not fetched from a patient record.
class HomeHealthSummary extends StatelessWidget {
  const HomeHealthSummary({super.key});

  static const items = [
    (Icons.calendar_today_outlined, 'Age', '26 years'),
    (Icons.female_rounded, 'Gender', 'Female'),
    (Icons.height_rounded, 'Height', '165 cm'),
    (Icons.monitor_weight_outlined, 'Weight', '60 kg'),
  ];

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14),
      border: Border.all(color: cardBorder)),
    child: LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth >= 310 ? 4 : 2;
      return Wrap(spacing: 0, runSpacing: 12, children: [
        for (var i = 0; i < items.length; i++)
          SizedBox(width: constraints.maxWidth / columns,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(border: i % columns == columns - 1 ? null :
                const Border(right: BorderSide(color: cardBorder))),
              child: Column(children: [
                Icon(items[i].$1, color: green, size: 23),
                const SizedBox(height: 4),
                Text(items[i].$2, textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 11)),
                const SizedBox(height: 2),
                Text(items[i].$3, textAlign: TextAlign.center, style: const TextStyle(color: navy, fontSize: 12, fontWeight: FontWeight.w600)),
              ]),
            )),
      ]);
    }),
  );
}
