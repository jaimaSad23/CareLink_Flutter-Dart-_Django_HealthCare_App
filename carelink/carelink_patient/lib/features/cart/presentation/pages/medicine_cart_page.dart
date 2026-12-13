import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../medicines/presentation/utils/helpers.dart';
import '../../../payments/domain/payment_details.dart';
import '../../../payments/presentation/pages/payment_page.dart';
import '../../data/medicine_cart_service.dart';
import '../../domain/medicine_cart_item.dart';
import '../../domain/medicine_cart_totals.dart';
import '../../domain/medicine_order_receipt.dart';
import '../widgets/medicine_cart_item_card.dart';
import '../widgets/medicine_cart_panel.dart';
import '../widgets/medicine_cart_promo.dart';
import '../widgets/medicine_cart_summary.dart';
import '../widgets/medicine_delivery_sheet.dart';
import 'medicine_order_success_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class MedicineCartPage extends StatefulWidget {
  const MedicineCartPage({super.key});
  @override
  State<MedicineCartPage> createState() => _MedicineCartPageState();
}

class _MedicineCartPageState extends State<MedicineCartPage> {
  List<MedicineCartItem> _items = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String _promo = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  MedicineCartTotals get _totals => MedicineCartTotals(_items, _promo);
  bool get _canCheckout =>
      !_loading &&
      !_busy &&
      _error == null &&
      _items.isNotEmpty &&
      _items.every((item) => item.inStock && !item.requiresPrescription);

  Future<void> _load() async {
    if (_busy) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await MedicineCartService.fetch();
      if (!mounted) return;
      setState(() {
        _items = items;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  Future<void> _mutate(Future<List<MedicineCartItem>> Function() action) async {
    if (_busy || _loading) return;
    setState(() {
      _busy = true;
    });
    try {
      final items = await action();
      if (mounted) {
        setState(() {
          _items = items;
          if (items.isEmpty) _promo = '';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  void _browse() =>
      Navigator.of(context).pushNamedAndRemoveUntil('/medicines', (_) => false);

  Future<void> _checkout() async {
    if (!_canCheckout) return;
    setState(() {
      _busy = true;
    });
    MedicineOrderReceipt? receipt;
    try {
      final delivery = await showMedicineDeliverySheet(context);
      if (!mounted || delivery == null) return;
      final items = List<MedicineCartItem>.of(_items);
      final promo = _promo;
      final amount = _totals.total;
      receipt = await Navigator.of(context).push<MedicineOrderReceipt>(
        MaterialPageRoute(
          builder: (_) => PaymentPage<MedicineOrderReceipt>(
            confirmLabel: 'Submit Order',
            details: PaymentDetails(
              title: 'Medicine checkout',
              subtitle: '${items.length} different products · Order request',
              amount: amount,
              amountLabel: 'Order Total',
              payLaterTitle: 'Cash on Delivery',
              payLaterSubtitle:
                  'Payment due on delivery, subject to order confirmation',
            ),
            onConfirm: (selection) => MedicineCartService.checkout(
              items: items,
              address: delivery.address,
              note: delivery.note,
              promo: promo,
              selection: selection,
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
    if (!mounted) return;
    if (receipt != null) {
      final completed = receipt;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => MedicineOrderSuccessPage(receipt: completed),
        ),
      );
    } else {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      title: const Text(
        'Medicine Cart',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          onPressed: _loading || _busy ? null : _load,
          tooltip: 'Refresh cart',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: _buildBody(),
        ),
      ),
    ),
    bottomNavigationBar: _items.isEmpty
        ? null
        : SafeArea(
            top: false,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _canCheckout ? _checkout : null,
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  minimumSize: const Size(0, 52),
                ),
                child: Text(
                  'Proceed to Checkout · ${formatPrice(_totals.total)}',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
  );

  Widget _buildBody() {
    if (_loading) return const CareLinkSkeleton();
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: danger),
              ),
              TextButton(onPressed: _load, child: const Text('Try Again')),
            ],
          ),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'Your Medicines (${_items.length})',
          style: const TextStyle(
            color: navy,
            fontSize: 24,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        if (_items.isEmpty)
          MedicineCartPanel(
            child: Column(
              children: [
                const Icon(
                  Icons.shopping_cart_outlined,
                  size: 60,
                  color: green,
                ),
                const SizedBox(height: 10),
                const Text('Your medicine cart is empty.'),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: _browse,
                  child: const Text('Browse Medicines'),
                ),
              ],
            ),
          ),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: MedicineCartItemCard(
              item: item,
              busy: _busy,
              onQuantityChanged: (quantity) =>
                  _mutate(() => MedicineCartService.update(item.id, quantity)),
              onRemove: () =>
                  _mutate(() => MedicineCartService.remove(item.id)),
            ),
          ),
        if (_items.isNotEmpty) ...[
          OutlinedButton.icon(
            onPressed: _busy ? null : _browse,
            icon: const Icon(Icons.add),
            label: const Text('Add More Medicines'),
          ),
          const SizedBox(height: 12),
          MedicineCartPromo(
            code: _promo,
            busy: _busy,
            onChanged: (code) => setState(() {
              _promo = code;
            }),
          ),
          const SizedBox(height: 12),
          MedicineCartSummary(totals: _totals),
          const SizedBox(height: 12),
          if (_items.any((item) => !item.inStock || item.requiresPrescription))
            const Text(
              'Remove unavailable or prescription-required items before checkout.',
              style: TextStyle(color: danger),
            ),
          const Text(
            'Order requests are recorded in CareLink. Fulfilment is subject to confirmation.',
            style: TextStyle(color: muted),
          ),
        ],
      ],
    );
  }
}
