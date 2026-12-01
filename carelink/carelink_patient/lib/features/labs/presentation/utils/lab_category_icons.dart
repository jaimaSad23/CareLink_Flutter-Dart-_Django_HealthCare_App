import 'package:flutter/material.dart';

IconData labIcon(String category) => switch (category) {
  'Blood Tests' => Icons.bloodtype_outlined,
  'Imaging' => Icons.monitor_heart_outlined,
  'Heart Tests' => Icons.favorite_border,
  'Diabetes' => Icons.monitor_heart_outlined,
  'Urine Sample' => Icons.science_outlined,
  _ => Icons.biotech_outlined,
};
