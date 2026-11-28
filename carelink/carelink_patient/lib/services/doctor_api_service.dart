import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/doctor.dart';

class DoctorApiService {
  static const String baseUrl = 'http://127.0.0.1:8000/api/doctors/';

  static Future<List<Doctor>> getDoctors() async {
    final response = await http.get(Uri.parse(baseUrl));

    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);

      return data.map((json) => Doctor.fromJson(json)).toList();
    } else {
      throw Exception('Failed to load doctors: ${response.statusCode}');
    }
  }
}
