import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../domain/lab_models.dart';

Future<void> openLabLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // Report the user-visible launch failure below.
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not open the link.')),
    );
  }
}

Future<void> openCenterMap(BuildContext context, DiagnosticCenter center) => openLabLink(
  context,
  Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '${center.name}, ${center.address}, Bangladesh',
  }),
);
