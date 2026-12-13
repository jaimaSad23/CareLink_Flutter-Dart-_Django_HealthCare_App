import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/patient_bottom_navigation.dart';
import '../../data/lab_api_service.dart';
import '../../domain/lab_models.dart';
import '../utils/lab_filters.dart';
import '../../../../core/widgets/patient_header.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../widgets/lab_hero.dart';
import '../widgets/lab_search_bar.dart';
import '../widgets/lab_category_filter.dart';
import '../widgets/lab_test_card.dart';
import '../widgets/diagnostic_center_card.dart';
import '../widgets/lab_panel.dart';
import '../widgets/lab_heading.dart';
import '../widgets/lab_error.dart';
import 'lab_test_details_page.dart';
import 'lab_results_page.dart';

class LabTestsPage extends StatefulWidget {
  const LabTestsPage({super.key});

  @override
  State<LabTestsPage> createState() => _LabTestsPageState();
}

class _LabTestsPageState extends State<LabTestsPage> {
  late Future<LabCatalogue> _catalogueFuture;
  String _selectedCategory = 'All Tests';
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _catalogueFuture = LabApiService.catalogue();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _catalogueFuture = LabApiService.catalogue();
    });
  }

  void _openResults() =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const LabResultsPage()));

  void _openTestDetails(LabTest test) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => LabTestDetailsPage(test: test)));

  void _resetFilters() {
    setState(() {
      _selectedCategory = 'All Tests';
      _searchQuery = '';
      _searchController.clear();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: PostLoginBackground(
      child: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      const PatientHeader(),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _openResults,
                          icon: const Icon(
                            Icons.assignment_outlined,
                            color: deepMint,
                          ),
                          label: const Text(
                            'My tests and reports',
                            style: TextStyle(color: deepMint),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      const LabHero(),
                      const SizedBox(height: 14),
                      const Text(
                        'Fees and appointment availability are subject to confirmation by the diagnostic center.',
                        style: TextStyle(color: muted, fontSize: 12),
                      ),
                      const SizedBox(height: 12),
                      LabSearchBar(
                        controller: _searchController,
                        onChanged: (value) => setState(
                          () => _searchQuery = value.trim().toLowerCase(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      FutureBuilder<LabCatalogue>(
                        future: _catalogueFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState !=
                              ConnectionState.done) {
                            return const Center(
                              child: Padding(
                                padding: EdgeInsets.all(30),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          if (snapshot.hasError) {
                            return LabError(
                              message: snapshot.error.toString(),
                              retry: _reload,
                            );
                          }
                          final catalogue = snapshot.data!;
                          final categories = labCategories(catalogue.tests);
                          final tests = filterLabTests(
                            catalogue.tests,
                            _selectedCategory,
                            _searchQuery,
                          );
                          final centers = filterDiagnosticCenters(
                            catalogue.centers,
                            _searchQuery,
                          );
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              LabCategoryFilter(
                                categories: categories,
                                selectedCategory: _selectedCategory,
                                onSelected: (category) => setState(
                                  () => _selectedCategory = category,
                                ),
                              ),
                              LabHeading(
                                'Available Tests',
                                Icons.science_outlined,
                                action: TextButton(
                                  onPressed: _resetFilters,
                                  child: const Text('All tests'),
                                ),
                              ),
                              if (tests.isEmpty)
                                const LabPanel(
                                  child: Text('No matching tests.'),
                                ),
                              for (final test in tests)
                                LabTestCard(
                                  test: test,
                                  onSelect: () => _openTestDetails(test),
                                ),
                              const LabHeading(
                                'Available Diagnostic Centers',
                                Icons.local_hospital_outlined,
                              ),
                              if (centers.isEmpty)
                                const LabPanel(
                                  child: Text('No matching centers.'),
                                ),
                              for (final center in centers)
                                DiagnosticCenterCard(center: center),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _openResults,
                                  icon: const Icon(Icons.assignment_outlined),
                                  label: const Text(
                                    'My Lab Bookings & Test Results',
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: PatientBottomNavigation(selectedTab: 'Labs'),
    ),
  );
}
