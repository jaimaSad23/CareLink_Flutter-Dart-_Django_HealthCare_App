import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/doctor.dart';
import '../../../core/network/api_config.dart';

class DoctorApiService {
  static const String baseUrl = ApiConfig.doctorsUrl;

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
