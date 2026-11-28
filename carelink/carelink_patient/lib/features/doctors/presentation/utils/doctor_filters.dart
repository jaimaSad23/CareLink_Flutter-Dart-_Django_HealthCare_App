import '../../domain/doctor.dart';

/// Pure filtering/sorting logic, independent of Flutter widgets and the API.
List<Doctor> filterDoctors(
  List<Doctor> doctors, {
  required String searchText,
  required String selectedSpecialty,
  required String sortBy,
}) {
    final query = searchText.trim().toLowerCase();

    final filtered = doctors.where((doctor) {
      final matchesSpecialty =
          selectedSpecialty == 'All Specialties' ||
          doctor.specialty.toLowerCase() == selectedSpecialty.toLowerCase();

      final matchesSearch =
          doctor.fullName.toLowerCase().contains(query) ||
          doctor.specialty.toLowerCase().contains(query) ||
          doctor.hospital.toLowerCase().contains(query);

      return matchesSpecialty && matchesSearch;
    }).toList();

    if (sortBy == 'Fee: Low to High') {
      filtered.sort((a, b) => a.consultationFee.compareTo(b.consultationFee));
    } else if (sortBy == 'Fee: High to Low') {
      filtered.sort((a, b) => b.consultationFee.compareTo(a.consultationFee));
    } else if (sortBy == 'Experience') {
      filtered.sort((a, b) => b.experienceYears.compareTo(a.experienceYears));
    } else if (sortBy == 'Rating: High to Low') {
      filtered.sort((a, b) => (b.rating ?? -1).compareTo(a.rating ?? -1));
    } else if (sortBy == 'Rating: Low to High') {
      filtered.sort((a, b) => (a.rating ?? double.infinity).compareTo(b.rating ?? double.infinity));
    } else if (sortBy == 'Name') {
      filtered.sort((a, b) => a.fullName.compareTo(b.fullName));
    }

    return filtered;
  }
