import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../data/lab_cart_service.dart';
import '../../data/medicine_cart_service.dart';
import '../pages/cart_page.dart';

/// Both independent carts share the same red-dot indicator.
class CartIcon extends StatefulWidget {
  const CartIcon({super.key, this.size = 26, this.width = 40});
  final double size, width;
  @override
  State<CartIcon> createState() => _CartIconState();
}

class _CartIconState extends State<CartIcon> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  void _refresh() {
    LabCartService.refreshBadge();
    MedicineCartService.refreshBadge();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: 40,
    child: IconButton(
      tooltip: 'Cart',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(),
      onPressed: () async {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const CartPage()));
        if (mounted) _refresh();
      },
      icon: ListenableBuilder(
        listenable: Listenable.merge([
          LabCartService.count,
          MedicineCartService.count,
        ]),
        builder: (context, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(Icons.shopping_cart_outlined, color: navy, size: widget.size),
            if (LabCartService.count.value > 0 ||
                MedicineCartService.count.value > 0)
              Positioned(
                right: -1,
                top: -1,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
