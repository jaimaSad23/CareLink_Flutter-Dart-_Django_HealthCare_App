// medicine_details_page.dart
// PAGE 2: Medicine Details Page.
//
// What this page does:
//   1. It receives the id of the medicine (from the card that was tapped).
//   2. It asks the API for the full details of that medicine.
//   3. It shows picture, price, tags, quantity, overview, usage & safety, delivery info.
//   4. The user can change the quantity. Add to Cart / Buy Now connect to the medicine cart.

import 'package:flutter/material.dart';

import '../../domain/medicine_model.dart';
import '../../../cart/data/medicine_cart_service.dart';
import '../../../cart/presentation/pages/medicine_cart_page.dart';
import '../../data/medicine_api_service.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';
import '../widgets/details_bottom_bar.dart';
import '../widgets/info_card.dart';
import '../widgets/info_chip.dart';
import '../widgets/medicine_image.dart';
import '../widgets/quantity_selector.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class MedicineDetailsPage extends StatefulWidget {
  final int medicineId; // which medicine to show

  const MedicineDetailsPage({super.key, required this.medicineId});

  @override
  State<MedicineDetailsPage> createState() => _MedicineDetailsPageState();
}

class _MedicineDetailsPageState extends State<MedicineDetailsPage> {
  final MedicineApiService api = MedicineApiService();

  // ----- The data that the screen shows -----
  MedicineModel? medicine; // "?" means: empty (null) until the API answers
  int quantity = 1;
  bool isLoading = true;
  bool _addingToCart = false;
  String errorMessage = '';

  // Runs one time when the page opens
  @override
  void initState() {
    super.initState();
    loadMedicine();
  }

  // ----- Ask the API for this medicine's full details -----
  Future<void> loadMedicine() async {
    try {
      // widget.medicineId = the id that was given to this page
      final result = await api.getMedicineById(widget.medicineId);
      if (!mounted) return;
      setState(() {
        medicine = result;
        errorMessage = '';
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = 'Could not load medicine details.';
        isLoading = false;
      });
    }
  }

  void retry() {
    setState(() {
      isLoading = true;
    });
    loadMedicine();
  }

  Future<void> _addToCart(MedicineModel item, {bool openCart = false}) async {
    if (_addingToCart || !item.inStock) return;
    final selectedQuantity = quantity;
    setState(() {
      _addingToCart = true;
    });
    try {
      await MedicineCartService.add(item.id, selectedQuantity);
      if (!mounted) return;
      if (openCart) {
        await Navigator.of(context)
            .push(MaterialPageRoute(builder: (_) => const MedicineCartPage()));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$selectedQuantity x ${item.name} added to cart'),
          ),
        );
      }
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted)
        setState(() {
          _addingToCart = false;
        });
    }
  }

  // ===================== SCREEN =====================
  @override
  Widget build(BuildContext context) {
    final item = medicine; // copy to a short name (also makes Dart sure it is not null below)

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: CareLinkAppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: navy,
        scrolledUnderElevation: 0,
        leading: BackButton(onPressed: () => Navigator.maybePop(context)),
        automaticallyImplyLeading: false,
        title: const Text(
          'Medicine Details',
          style: TextStyle(
            color: navy,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
      ),
      body: Container(
        // soft mint background that fades to white, like the design
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [mint, Color(0xFFF6FBF9)],
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: buildBody(item),
          ),
        ),
      ),
      // The bottom bar is shown only after the medicine has loaded
      bottomNavigationBar: item == null
          ? null
          : DetailsBottomBar(
              totalPrice: item.price * quantity,
              medicineName: item.name,
              quantity: quantity,
              inStock: item.inStock && !_addingToCart,
              onAddToCart: () => _addToCart(item),
              onBuyNow: () => _addToCart(item, openCart: true),
            ),
    );
  }

  // Decides what to show: loading circle, error, or the real content
  Widget buildBody(MedicineModel? item) {
    if (isLoading) {
      return const CareLinkSkeleton();
    }

    if (item == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(errorMessage, style: const TextStyle(color: danger)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: retry, child: const Text('Try Again')),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        buildTopCard(item),
        const SizedBox(height: 12),
        // ----- Medicine Overview -----
        InfoCard(
          icon: Icons.description_outlined,
          title: 'Medicine Overview',
          child: Text(
            item.overview,
            style: const TextStyle(fontSize: 14, color: muted),
          ),
        ),
        const SizedBox(height: 12),
        // ----- Usage & Safety (one bullet for each line) -----
        InfoCard(
          icon: Icons.shield_outlined,
          title: 'Usage & Safety',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final point in item.usagePoints) buildBulletPoint(point),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // ----- Delivery Information -----
        InfoCard(
          icon: Icons.local_shipping_outlined,
          title: 'Delivery Information',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildIconLine(Icons.location_on_outlined, item.deliveryInfo),
              const SizedBox(height: 6),
              buildIconLine(
                Icons.receipt_long_outlined,
                item.requiresPrescription
                    ? 'Prescription required'
                    : 'Prescription not required',
              ),
            ],
          ),
        ),
      ],
    );
  }

  // White rounded card with a very soft shadow (used by the top card)
  BoxDecoration cardDecoration() {
    return BoxDecoration(
      color: mintSurface,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A13897A),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    );
  }

  // The big card at the top: picture + name + price + tags + quantity
  Widget buildTopCard(MedicineModel item) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: cardDecoration(),
      child: Column(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final stacked =
                  constraints.maxWidth < 270 ||
                  MediaQuery.textScalerOf(context).scale(14) > 19;
              final image = SizedBox(
                width: stacked ? double.infinity : constraints.maxWidth * 0.46,
                height: 180,
                child: MedicineImage(
                  imageUrl: item.imageUrl,
                  fit: BoxFit.contain,
                  label: item.name,
                  subtitle: item.genericName,
                ),
              );
              final details = buildProductDetails(item);
              if (stacked) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [image, const SizedBox(height: 12), details],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  image,
                  const SizedBox(width: 12),
                  Expanded(child: details),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          // Tags: category, used for, prescription
          // 3 equal tags in one row
          Row(
            children: [
              Expanded(
                child: InfoChip(icon: Icons.bolt, text: item.categoryName),
              ),
              if (item.usedFor.isNotEmpty) ...[
                const SizedBox(width: 6),
                Expanded(
                  child: InfoChip(icon: Icons.thermostat, text: item.usedFor),
                ),
              ],
              const SizedBox(width: 6),
              Expanded(
                child: InfoChip(
                  icon: Icons.medical_services_outlined,
                  text: item.requiresPrescription
                      ? 'Prescription'
                      : 'Non-prescription',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Quantity (in its own bordered box)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorder),
            ),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 8,
              children: [
                const Text(
                  'Quantity',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: navy,
                  ),
                ),
                QuantitySelector(
                  quantity: quantity,
                  onChanged: (newQuantity) {
                    setState(() {
                      quantity = newQuantity;
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Natural height: longer names and manufacturer text can wrap.
  Widget buildProductDetails(MedicineModel item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: buildStockBadge(item.inStock),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.favorite_border, size: 18, color: navy),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          item.name,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: navy,
          ),
        ),
        Text(
          item.genericName,
          style: const TextStyle(fontSize: 14, color: muted),
        ),
        const SizedBox(height: 4),
        buildIconLine(Icons.medication_outlined, item.dosageForm),
        const SizedBox(height: 4),
        Text(
          formatPrice(item.price),
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: green,
          ),
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: buildIconLine(Icons.factory_outlined, item.manufacturer),
            ),
            const Icon(Icons.chevron_right, size: 18, color: navy),
          ],
        ),
      ],
    );
  }

  // Green "In Stock" or red "Out of Stock" label
  Widget buildStockBadge(bool inStock) {
    final Color color = inStock ? green : danger;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: inStock ? mint : const Color(0xFFFDE8E8),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            inStock ? Icons.check_circle : Icons.cancel,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              inStock ? 'In Stock' : 'Out of Stock',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // One line of text with a small icon in front
  Widget buildIconLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: muted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, color: muted)),
        ),
      ],
    );
  }

  // One bullet point:  • text
  Widget buildBulletPoint(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Icon(Icons.circle, size: 7, color: green),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, color: muted),
            ),
          ),
        ],
      ),
    );
  }
}
