class Doctor {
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

  Doctor({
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
  });

  factory Doctor.fromJson(Map<String, dynamic> json) {
    return Doctor(
      id: json['id'],
      fullName: json['full_name'] ?? '',
      specialty: json['specialty'] ?? '',
      qualifications: json['qualifications'] ?? '',
      hospital: json['hospital'] ?? '',
      experienceYears: json['experience_years'] ?? 0,
      consultationFee:
          double.tryParse(json['consultation_fee'].toString()) ?? 0.0,
      about: json['about'] ?? '',
      photoUrl: json['photo_url'],
      isActive: json['is_active'] ?? true,
    );
  }
}
