// filter_sheet.dart
// The Filter panel that slides up from the bottom when the filter icon is tapped.
// It lets the user choose: sort order, "in stock only", price range.
// Apply -> closes the sheet and gives the new FilterOptions back to the page.

import 'package:flutter/material.dart';

import '../../domain/filter_options.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../utils/helpers.dart';

// Opens the sheet. The result is the new FilterOptions (or null if the user just closed it).
Future<FilterOptions?> showFilterSheet(
  BuildContext context,
  FilterOptions current,
) {
  return showModalBottomSheet<FilterOptions>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (context) => FilterSheet(current: current),
  );
}

class FilterSheet extends StatefulWidget {
  final FilterOptions current;

  const FilterSheet({super.key, required this.current});

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  // The sort choices: the first text is sent to the API, the second text is shown to the user
  static const Map<String, String> sortChoices = {
    'default': 'Default',
    'price_asc': 'Price: Low to High',
    'price_desc': 'Price: High to Low',
    'name_asc': 'Name: A to Z',
  };

  // The choices made so far (they start with the values that are already applied)
  late String sort = widget.current.sort;
  late bool inStockOnly = widget.current.inStockOnly;
  late RangeValues priceRange = widget.current.priceRange;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title + Reset
          Row(
            children: [
              const Text(
                'Filters',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: navy,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () {
                  setState(() {
                    sort = 'default';
                    inStockOnly = false;
                    priceRange = const RangeValues(0, maxFilterPrice);
                  });
                },
                child: const Text('Reset'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // ----- Sort by -----
          const Text(
            'Sort by',
            style: TextStyle(fontWeight: FontWeight.bold, color: navy),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              for (final entry in sortChoices.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: sort == entry.key,
                  selectedColor: mint,
                  onSelected: (selected) {
                    setState(() {
                      sort = entry.key;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),

          // ----- In stock only -----
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'In stock only',
              style: TextStyle(fontWeight: FontWeight.bold, color: navy),
            ),
            activeThumbColor: green,
            value: inStockOnly,
            onChanged: (value) {
              setState(() {
                inStockOnly = value;
              });
            },
          ),

          // ----- Price range -----
          Row(
            children: [
              const Text(
                'Price range',
                style: TextStyle(fontWeight: FontWeight.bold, color: navy),
              ),
              const Spacer(),
              Text(
                '${formatPrice(priceRange.start)} - ${priceRange.end >= maxFilterPrice ? '${formatPrice(maxFilterPrice)}+' : formatPrice(priceRange.end)}',
                style: const TextStyle(color: muted),
              ),
            ],
          ),
          RangeSlider(
            values: priceRange,
            min: 0,
            max: maxFilterPrice,
            divisions: 50, // steps of 10
            activeColor: green,
            onChanged: (values) {
              setState(() {
                priceRange = values;
              });
            },
          ),
          const SizedBox(height: 8),

          // ----- Apply -----
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                // pop = close the sheet and send the choices back to the page
                Navigator.pop(
                  context,
                  FilterOptions(
                    sort: sort,
                    inStockOnly: inStockOnly,
                    priceRange: priceRange,
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: green,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text('Apply Filters'),
            ),
          ),
        ],
      ),
    );
  }
}
