/// Doctor information parsed from Django's doctor-list JSON endpoint.
class Doctor {
  const Doctor({
    required this.id,
    required this.fullName,
    required this.specialty,
    required this.qualifications,
    required this.hospital,
    required this.experienceYears,
    required this.consultationFee,
    required this.about,
    this.photoUrl,
    required this.isActive,
    this.rating,
    this.ratingCount = 0,
  });

  final int id;
  final String fullName;
  final String specialty;
  final String qualifications;
  final String hospital;
  final int experienceYears;
  final double consultationFee;
  final String about;
  final String? photoUrl;
  final bool isActive;
  final double? rating;
  final int ratingCount;

  factory Doctor.fromJson(Map<String, dynamic> json) {
    int integer(dynamic value) => value is num
        ? value.toInt()
        : int.tryParse(value?.toString() ?? '') ?? 0;
    double number(dynamic value) => value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '') ?? 0.0;
    final rawRating = json['rating'];
    return Doctor(
      id: integer(json['id']),
      fullName: json['full_name']?.toString() ?? '',
      specialty: json['specialty']?.toString() ?? '',
      qualifications: json['qualifications']?.toString() ?? '',
      hospital: json['hospital']?.toString() ?? '',
      experienceYears: integer(json['experience_years']),
      consultationFee: number(json['consultation_fee']),
      about: json['about']?.toString() ?? '',
      photoUrl: json['photo_url']?.toString(),
      isActive: json['is_active'] == true,
      rating: rawRating == null ? null : double.tryParse(rawRating.toString()),
      ratingCount: integer(json['rating_count']),
    );
  }
}
