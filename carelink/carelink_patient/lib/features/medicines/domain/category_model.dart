// category_model.dart
// A "model" is a Dart class that holds ONE row of data that came from the API.
// This one holds one category (example: Pain Relief).

class CategoryModel {
  final int id;
  final String name;
  final String icon;

  CategoryModel({required this.id, required this.name, required this.icon});

  // Builds a CategoryModel from the JSON that Django sent.
  // JSON example:  {"id": 1, "name": "Pain Relief", "icon": "pain"}
  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: json['id'],
      name: json['name'],
      icon: json['icon'],
    );
  }
}
