import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';

String labMoney(double value) => '৳ ${value.toStringAsFixed(2)}';
String labDate(BuildContext context, DateTime utc) => MaterialLocalizations.of(context).formatMediumDate(utc.toUtc().add(const Duration(hours: 6)));
String labTime(BuildContext context, DateTime utc) => MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(utc.toUtc().add(const Duration(hours: 6))));
String labWhen(BuildContext context, DateTime utc) => '${labDate(context,utc)} · ${labTime(context,utc)} (BD time)';

IconData labIcon(String category) => switch(category) {
  'Blood Tests' => Icons.bloodtype_outlined,
  'Imaging' => Icons.monitor_heart_outlined,
  'Heart Tests' => Icons.favorite_border,
  'Diabetes' => Icons.monitor_heart_outlined,
  'Urine Sample' => Icons.science_outlined,
  _ => Icons.biotech_outlined,
};

Future<void> openLabLink(BuildContext context, Uri uri) async {
  try {
    if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
  } catch (_) { /* Report user-visible launch failure below. */ }
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the link.')));
}

Future<void> openCenterMap(BuildContext context, DiagnosticCenter center) => openLabLink(context,
  Uri.https('www.google.com','/maps/search/',{'api':'1','query':'${center.name}, ${center.address}, Bangladesh'}));

class LabPanel extends StatelessWidget {
  const LabPanel({super.key, required this.child, this.padding = const EdgeInsets.all(14)});
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Container(padding: padding,
    decoration: BoxDecoration(color: Colors.white,borderRadius: BorderRadius.circular(16),border: Border.all(color: cardBorder)),child: child);
}

class LabHeading extends StatelessWidget {
  const LabHeading(this.title, this.icon,{super.key, this.action});
  final String title;
  final IconData icon;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(top: 18,bottom: 9),child: Row(children: [
    Icon(icon,color: green,size: 23),const SizedBox(width: 8),Expanded(child: Text(title,style: const TextStyle(color: navy,fontWeight: FontWeight.bold,fontSize: 18))),
    if(action!=null) action!,
  ]));
}

class LabError extends StatelessWidget {
  const LabError({super.key,required this.message,required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) => LabPanel(child: Column(children: [Text(message,textAlign: TextAlign.center,style: const TextStyle(color: navy)),TextButton(onPressed: retry,child: const Text('Retry'))]));
}
