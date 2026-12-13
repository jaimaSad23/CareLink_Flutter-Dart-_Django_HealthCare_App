import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../../data/lab_api_service.dart';
import '../utils/lab_formatters.dart';
import '../utils/lab_links.dart';
import '../widgets/lab_panel.dart';
import '../widgets/lab_error.dart';
import '../widgets/lab_report_card.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/widgets/carelink_skeleton.dart';

class LabReportPage extends StatefulWidget {
  const LabReportPage({super.key, required this.booking});
  final LabBooking booking;

  @override
  State<LabReportPage> createState() => _LabReportPageState();
}

class _LabReportPageState extends State<LabReportPage> {
  late Future<LabReport> _reportFuture;

  @override
  void initState() {
    super.initState();
    _reportFuture = LabApiService.report(widget.booking.id);
  }

  void _reload() {
    setState(() {
      _reportFuture = LabApiService.report(widget.booking.id);
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      title: const Text('Detailed Report'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          LabPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.booking.testName,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(widget.booking.centerName),
                Text(labConfirmedWhen(context, widget.booking.startsAt)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FutureBuilder<LabReport>(
            future: _reportFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const CareLinkSkeleton();
              }
              if (snapshot.hasError) {
                return LabError(
                  message: snapshot.error.toString(),
                  retry: _reload,
                );
              }
              return LabReportCard(
                report: snapshot.data!,
                onDownload: () => downloadLabReport(context, widget.booking.id),
              );
            },
          ),
        ],
      ),
    ),
  );
}
