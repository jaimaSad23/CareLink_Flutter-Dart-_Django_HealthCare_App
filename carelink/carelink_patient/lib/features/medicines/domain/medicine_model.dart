// medicine_model.dart
// Holds ONE medicine that came from the API.
//
// The same class is used on both pages:
//   - Shopping page API sends only a few fields (name, price, image ...)
//   - Details page API sends ALL fields
// The fields that the shopping API does not send get an empty default value ('' or false).

class MedicineModel {
  final int id;
  final String name;
  final String genericName;
  final double price;
  final String imageUrl;
  final bool inStock;

  // Extra fields (only come from the details API)
  final String categoryName;
  final String dosageForm;
  final String manufacturer;
  final String usedFor;
  final bool requiresPrescription;
  final String overview;
  final String usageSafety;
  final String deliveryInfo;

  MedicineModel({
    required this.id,
    required this.name,
    required this.genericName,
    required this.price,
    required this.imageUrl,
    required this.inStock,
    required this.categoryName,
    required this.dosageForm,
    required this.manufacturer,
    required this.usedFor,
    required this.requiresPrescription,
    required this.overview,
    required this.usageSafety,
    required this.deliveryInfo,
  });

  // Builds a MedicineModel from JSON.
  // "?? ''" means: if this field is missing, use an empty text instead.
  factory MedicineModel.fromJson(Map<String, dynamic> json) {
    return MedicineModel(
      id: json['id'],
      name: json['name'],
      genericName: json['generic_name'],
      // Django sends price as text ("8.00"), so we convert it to a number.
      price: double.parse(json['price'].toString()),
      imageUrl: json['image_url'] ?? '',
      inStock: json['in_stock'],
      categoryName: json['category_name'] ?? '',
      dosageForm: json['dosage_form'] ?? '',
      manufacturer: json['manufacturer'] ?? '',
      usedFor: json['used_for'] ?? '',
      requiresPrescription: json['requires_prescription'] ?? false,
      overview: json['overview'] ?? '',
      usageSafety: json['usage_safety'] ?? '',
      deliveryInfo: json['delivery_info'] ?? '',
    );
  }

  // The usage_safety text has ONE point per line.
  // This splits it into a list of points, so the page can show them as bullets.
  List<String> get usagePoints {
    return usageSafety
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();
  }
}
