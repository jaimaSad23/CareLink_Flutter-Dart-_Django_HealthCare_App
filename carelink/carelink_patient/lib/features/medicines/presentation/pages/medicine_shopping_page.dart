// medicine_shopping_page.dart
// PAGE 1: Medicine Shopping Page.
//
// What this page does:
//   1. When it opens, it loads the categories and ALL medicines from the API.
//   2. When the user types in the search box, it loads the matching medicines.
//   3. When the user taps a category chip, it loads that category's medicines.
//   4. When the user taps a medicine card, it opens the Medicine Details page.
//
// "StatefulWidget" is used because the screen CHANGES (loading -> list, new search ...).
// Whenever we change a variable inside setState(() { ... }), Flutter redraws the screen.

import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/category_model.dart';
import '../../domain/filter_options.dart';
import '../../domain/medicine_model.dart';
import '../../data/medicine_api_service.dart';
import '../../../cart/data/medicine_cart_service.dart';
import '../../../../core/network/medication_api_client.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../utils/category_icons.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../widgets/category_chip.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/medicine_card.dart';
import '../widgets/prescription_banner.dart';
import '../widgets/search_box.dart';
import '../../../../core/widgets/patient_header.dart';
import '../../../../core/widgets/post_login_background.dart';
import 'medicine_details_page.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class MedicineShoppingPage extends StatefulWidget {
  const MedicineShoppingPage({super.key});

  @override
  State<MedicineShoppingPage> createState() => _MedicineShoppingPageState();
}

class _MedicineShoppingPageState extends State<MedicineShoppingPage> {
  final MedicineApiService api = MedicineApiService();
  final TextEditingController searchController = TextEditingController();

  // ----- The data that the screen shows (these change over time) -----
  List<CategoryModel> categories = [];
  List<MedicineModel> medicines = [];
  int? selectedCategoryId; // null means "All Medicines" is selected
  FilterOptions filter =
      const FilterOptions(); // what the user chose in the Filter sheet
  bool showAll = false; // false -> only the first 6 medicines, true -> all medicines ("View All")
  Timer? _searchDebounce;
  int _requestId = 0;
  int? _addingMedicineId;
  bool isLoading = true; // true -> show the loading circle
  String categoryError = '';
  String errorMessage = ''; // not empty -> show the error text

  // initState runs ONE time, when the page opens.
  @override
  void initState() {
    super.initState();
    loadCategories();
    loadMedicines();
  }

  // dispose runs when the page closes. We free the search box memory.
  @override
  void dispose() {
    _searchDebounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  // ----- Ask the API for the categories -----
  Future<void> loadCategories() async {
    try {
      final result = await api.getCategories();
      if (!mounted) return; // the page was closed while waiting, so do nothing
      setState(() {
        categories = result;
        categoryError = '';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        categoryError = e is ApiException ? e.message : 'Could not load categories.';
      });
    }
  }

  // ----- Ask the API for the medicines (uses the search text + selected category) -----
  Future<void> loadMedicines() async {
    final requestId = ++_requestId;
    if (mounted) setState(() => isLoading = true);
    try {
      final result = await api.getMedicines(
        search: searchController.text,
        categoryId: selectedCategoryId,
        filter: filter,
      );
      if (!mounted || requestId != _requestId) return;
      setState(() {
        medicines = result;
        errorMessage = '';
        isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() {
        errorMessage = e is ApiException ? e.message : 'Could not load medicines.';
        isLoading = false;
      });
    }
  }

  // Called when a category chip is tapped
  void selectCategory(int? categoryId) {
    setState(() {
      selectedCategoryId = categoryId;
    });
    loadMedicines();
  }

  // Called when the filter icon (in the search box) is tapped
  Future<void> openFilter() async {
    // wait until the user closes the sheet; result = the new choices (null if just closed)
    final result = await showFilterSheet(context, filter);
    if (!mounted || result == null) return;
    setState(() {
      filter = result;
    });
    loadMedicines();
  }

  // Called when "Try Again" is tapped
  void retry() {
    setState(() {
      isLoading = true;
    });
    loadCategories();
    loadMedicines();
  }

  // Opens the details page of one medicine
  void openDetails(MedicineModel medicine) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MedicineDetailsPage(medicineId: medicine.id),
      ),
    );
  }

  // Shopping cards add one unit; the details page allows a custom quantity.
  Future<void> _addToCart(MedicineModel medicine) async {
    if (_addingMedicineId != null || !medicine.inStock) return;
    setState(() {
      _addingMedicineId = medicine.id;
    });
    try {
      await MedicineCartService.add(medicine.id, 1);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('1 x ${medicine.name} added to cart')),
        );
    } on ApiException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Could not add medicine. Check your cart and try again.',
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _addingMedicineId = null;
        });
      }
    }
  }

  // ===================== SCREEN =====================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      bottomNavigationBar: SafeArea(
        top: false,
        child: PatientBottomNavigation(selectedTab: 'Medicines'),
      ),
      body: PostLoginBackground(
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 980),
              child: LayoutBuilder(
                builder: (context, constraints) => CustomScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    SliverToBoxAdapter(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                            child: PatientHeader(),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    const Expanded(child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Medicines', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: navy)),
                                        SizedBox(height: 6),
                                        Text('Order medicines and health essentials, delivered to your doorstep.', style: TextStyle(fontSize: 14, color: muted)),
                                      ],
                                    )),
                                    const SizedBox(width: 10),
                                    Flexible(child: ClipRRect(
                                      borderRadius: BorderRadius.circular(20),
                                      child: Image.asset('assets/images/medicine_header_bg.png', fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(Icons.medication_outlined, color: green, size: 60)),
                                    )),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                SearchBox(
                                  controller: searchController,
                                  onChanged: (text) {
                                    _searchDebounce?.cancel();
                                    _searchDebounce = Timer(const Duration(milliseconds: 350), loadMedicines);
                                  },
                                  onFilterTap: openFilter,
                                  isFilterActive: filter.isActive,
                                ),
                                const SizedBox(height: 16),
                                buildCategoryList(),
                                const SizedBox(height: 16),
                                const PrescriptionBanner(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      sliver: DecoratedSliver(
                        decoration: BoxDecoration(
                          color: mintSurface,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: cardBorder),
                        ),
                        sliver: SliverPadding(
                          padding: const EdgeInsets.all(10),
                          sliver: SliverMainAxisGroup(
                            slivers: [
                              SliverToBoxAdapter(
                                child: buildMedicineSectionTitle(),
                              ),
                              const SliverToBoxAdapter(
                                child: SizedBox(height: 8),
                              ),
                              buildMedicineGrid(constraints.maxWidth),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // The horizontal list of category chips
  Widget buildCategoryList() {
    if (categoryError.isNotEmpty && categories.isEmpty) {
      return Row(children: [
        Expanded(child: Text(categoryError, style: const TextStyle(color: danger))),
        TextButton(onPressed: loadCategories, child: const Text('Retry')),
      ]);
    }
    return SizedBox(
      height: 82,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          // The first chip is always "All Medicines" (it is not saved in the database)
          CategoryChip(
            label: 'All Medicines',
            icon: Icons.medication_outlined,
            isSelected: selectedCategoryId == null,
            onTap: () => selectCategory(null),
          ),
          // One chip for each category that came from the API
          for (final category in categories)
            CategoryChip(
              label: category.name,
              icon: iconForCategory(category.icon),
              isSelected: selectedCategoryId == category.id,
              onTap: () => selectCategory(category.id),
            ),
        ],
      ),
    );
  }

  // "Available Medicines ............ View All"
  Widget buildMedicineSectionTitle() {
    return Row(
      children: [
        const Icon(Icons.local_fire_department, color: danger),
        const SizedBox(width: 6),
        const Expanded(
          child: Text(
            'Available Medicines',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: TextButton(
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
            ),
            onPressed: () => setState(() => showAll = !showAll),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    showAll ? 'Show Less' : 'View All',
                    style: const TextStyle(color: navy),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  showAll ? Icons.arrow_upward : Icons.arrow_forward,
                  size: 16,
                  color: navy,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Decides what to show: loading circle, error, empty message, or the grid of cards
  Widget buildMedicineGrid(double availableWidth) {
    if (isLoading) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: CareLinkSkeleton(),
        ),
      );
    }
    if (errorMessage.isNotEmpty) {
      return SliverToBoxAdapter(
        child: Column(
          children: [
            const SizedBox(height: 24),
            Text(errorMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(color: danger)),
            const SizedBox(height: 8),
            ElevatedButton(onPressed: retry, child: const Text('Try Again')),
          ],
        ),
      );
    }
    if (medicines.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: Text('No medicines found')),
        ),
      );
    }
    final shownMedicines = showAll ? medicines : medicines.take(12).toList();
    final columns = availableWidth < 320 ? 1 : (availableWidth < 600 ? 2 : 3);
    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent:
            230.0 +
            (MediaQuery.textScalerOf(context).scale(14) - 14)
                    .clamp(0.0, 100.0)
                    .toDouble() *
                4,
      ),
      delegate: SliverChildBuilderDelegate((context, index) {
        final medicine = shownMedicines[index];
        return MedicineCard(
          medicine: medicine,
          onTap: () => openDetails(medicine),
          isAddingToCart: _addingMedicineId == medicine.id,
          onAddToCart: _addingMedicineId == null
              ? () => _addToCart(medicine)
              : null,
        );
      }, childCount: shownMedicines.length),
    );
  }
}
