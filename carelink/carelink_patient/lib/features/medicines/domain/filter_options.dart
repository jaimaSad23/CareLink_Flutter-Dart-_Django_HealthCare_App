// filter_options.dart
// Holds what the user chose in the Filter sheet: sort order, "in stock only", price range.
// The page keeps ONE FilterOptions object and gives it to the API service.

import 'package:flutter/material.dart';

// The right end of the price slider. If the slider is at this end, we do NOT send a max price
// (so very expensive medicines are never hidden by mistake).
const double maxFilterPrice = 500;

class FilterOptions {
  final String sort; // 'default', 'price_asc', 'price_desc' or 'name_asc'
  final bool inStockOnly;
  final RangeValues priceRange;

  const FilterOptions({
    this.sort = 'default',
    this.inStockOnly = false,
    this.priceRange = const RangeValues(0, maxFilterPrice),
  });

  // true if the user changed anything (the page shows a small dot on the filter icon)
  bool get isActive {
    return sort != 'default' ||
        inStockOnly ||
        priceRange.start > 0 ||
        priceRange.end < maxFilterPrice;
  }
}
