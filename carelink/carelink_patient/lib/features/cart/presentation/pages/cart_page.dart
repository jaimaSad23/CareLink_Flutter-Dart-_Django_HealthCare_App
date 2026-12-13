import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../data/lab_cart_service.dart';
import '../../data/medicine_cart_service.dart';
import '../widgets/medicine_cart_panel.dart';
import 'lab_cart_page.dart';
import 'medicine_cart_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';

class CartPage extends StatefulWidget {
  const CartPage({super.key});
  @override
  State<CartPage> createState() => _CartPageState();
}

class _CartPageState extends State<CartPage> {
  @override
  void initState() {
    super.initState();
    LabCartService.refreshBadge();
    MedicineCartService.refreshBadge();
  }

  Widget _entry({
    required String title,
    required String noun,
    required IconData icon,
    required ValueNotifier<int> count,
    required Widget destination,
  }) => MedicineCartPanel(
    child: ValueListenableBuilder<int>(
      valueListenable: count,
      builder: (context, value, _) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: CircleAvatar(
          backgroundColor: mint,
          foregroundColor: green,
          child: Icon(icon),
        ),
        title: Text(
          title,
          style: const TextStyle(color: navy, fontWeight: FontWeight.bold),
        ),
        subtitle: Text('$value $noun${value == 1 ? '' : 's'}'),
        trailing: const Icon(Icons.arrow_forward_ios, color: green, size: 18),
        onTap: () =>
            Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => destination)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      scrolledUnderElevation: 0,
      title: const Text(
        'Your Cart',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Choose your cart',
                style: TextStyle(
                  color: navy,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Lab tests and medicine orders are kept separately.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 20),
              _entry(
                title: 'Lab Cart',
                noun: 'selected test',
                icon: Icons.biotech_outlined,
                count: LabCartService.count,
                destination: const LabCartPage(),
              ),
              const SizedBox(height: 12),
              _entry(
                title: 'Medicine Cart',
                noun: 'selected medicine',
                icon: Icons.medication_outlined,
                count: MedicineCartService.count,
                destination: const MedicineCartPage(),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
