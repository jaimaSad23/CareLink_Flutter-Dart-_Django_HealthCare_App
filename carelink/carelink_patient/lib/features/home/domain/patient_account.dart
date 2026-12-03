class PatientAccount {
  const PatientAccount({
    required this.id,
    required this.displayName,
    required this.username,
    required this.joinedAt,
    required this.isActive,
    this.email = '',
    this.phoneNumber = '',
    this.gender = '',
    this.bloodGroup = '',
    this.dateOfBirth,
    this.heightCm,
    this.weightKg,
    this.age,
    this.bmi,
  });

  final int id;
  final String displayName;
  final String username;
  final String email, phoneNumber, gender, bloodGroup;
  final DateTime? joinedAt;
  final bool isActive;
  final DateTime? dateOfBirth;
  final double? heightCm, weightKg, bmi;
  final int? age;

  static double? _number(dynamic value) =>
      double.tryParse(value?.toString() ?? '');

  factory PatientAccount.fromJson(Map<String, dynamic> json) {
    return PatientAccount(
      id: json['id'] as int,
      displayName: json['display_name'] as String,
      username: json['username'] as String,
      email: json['email']?.toString() ?? '',
      phoneNumber: json['phone_number']?.toString() ?? '',
      gender: json['gender']?.toString() ?? '',
      bloodGroup: json['blood_group']?.toString() ?? '',
      joinedAt: DateTime.tryParse(json['date_joined']?.toString() ?? ''),
      isActive: json['is_active'] == true,
      dateOfBirth: DateTime.tryParse(json['date_of_birth']?.toString() ?? ''),
      heightCm: _number(json['height_cm']),
      weightKg: _number(json['weight_kg']),
      age: int.tryParse(json['age']?.toString() ?? ''),
      bmi: _number(json['bmi']),
    );
  }
}
