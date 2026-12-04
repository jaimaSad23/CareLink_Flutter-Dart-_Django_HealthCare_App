import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/lab_models.dart';
import '../../data/lab_api_service.dart';

Future<void> openLabLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Report the user-visible launch failure below.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Could not open the link.')));
  }
}

Future<void> openCenterMap(BuildContext context, DiagnosticCenter center) =>
    openLabLink(
      context,
      Uri.https('www.google.com', '/maps/search/', {
        'api': '1',
        'query': '${center.name}, ${center.address}, Bangladesh',
      }),
    );

Future<void> downloadLabReport(BuildContext context, int bookingId) async {
  try {
    final uri = await LabApiService.reportDownload(bookingId);
    if (context.mounted) await openLabLink(context, uri);
  } catch (error) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(error.toString())));
    }
  }
}
