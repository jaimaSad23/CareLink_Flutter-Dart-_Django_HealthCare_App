class MedicineCartItem {
  const MedicineCartItem({
    required this.id,
    required this.medicineId,
    required this.name,
    required this.genericName,
    required this.dosageForm,
    required this.imageUrl,
    required this.unitPrice,
    required this.quantity,
    required this.inStock,
    required this.requiresPrescription,
  });

  final int id, medicineId, quantity;
  final String name, genericName, dosageForm, imageUrl;
  final double unitPrice;
  final bool inStock, requiresPrescription;
  int get lineCents => (unitPrice * 100).round() * quantity;

  factory MedicineCartItem.fromJson(Map<String, dynamic> json) =>
      MedicineCartItem(
        id: json['id'] as int,
        medicineId: json['medicine_id'] as int,
        name: json['name'] as String,
        genericName: json['generic_name'] as String,
        dosageForm: json['dosage_form'] as String,
        imageUrl: json['image_url'] as String,
        unitPrice: double.parse(json['unit_price'].toString()),
        quantity: json['quantity'] as int,
        inStock: json['in_stock'] as bool,
        requiresPrescription: json['requires_prescription'] as bool,
      );

  Map<String, dynamic> checkoutJson() => {
    'id': id,
    'quantity': quantity,
    'unit_price': unitPrice.toStringAsFixed(2),
  };
}
