import 'package:flutter/material.dart';

import '../../../../core/theme/carelink_colors.dart';
import '../../domain/lab_models.dart';
import '../../data/lab_api_service.dart';
import '../utils/lab_links.dart';
import '../widgets/lab_panel.dart';
import '../widgets/lab_heading.dart';
import '../widgets/lab_error.dart';
import '../widgets/lab_booking_card.dart';
import '../widgets/lab_ai_insights.dart';
import '../widgets/uploaded_lab_documents.dart';
import 'lab_report_page.dart';
import '../../../ai_assistant/presentation/pages/ai_assistant_page.dart';
import '../../../../core/widgets/carelink_app_bar.dart';
import '../../../../core/network/session_http.dart';

class LabResultsPage extends StatefulWidget {
  const LabResultsPage({super.key});

  @override
  State<LabResultsPage> createState() => _LabResultsPageState();
}

class _LabResultsPageState extends State<LabResultsPage> {
  late Future<List<LabBooking>> _bookingsFuture;
  int _documentsRevision = 0;

  @override
  void initState() {
    super.initState();
    _bookingsFuture = LabApiService.bookings();
  }

  Future<void> _refresh() async {
    final request = LabApiService.bookings();
    setState(() {
      _bookingsFuture = request;
      _documentsRevision++;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder displays the error and retry action.
    }
  }

  Widget _bookingCard(LabBooking booking) => LabBookingCard(
    booking: booking,
    onDownload: () => downloadLabReport(context, booking.id),
    onViewReport: () => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => LabReportPage(booking: booking))),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    appBar: CareLinkAppBar(
      backgroundColor: Colors.transparent,
      foregroundColor: navy,
      title: const Text(
        'Test Results',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      actions: [
        IconButton(
          onPressed: _refresh,
          tooltip: 'Refresh',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: RefreshIndicator(
            onRefresh: () async {
              SessionHttp.invalidate();
              await _refresh();
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                UploadedLabDocuments(key: ValueKey(_documentsRevision)),
                const Text(
                  'Recent Test Summaries',
                  style: TextStyle(
                    color: navy,
                    fontWeight: FontWeight.bold,
                    fontSize: 23,
                  ),
                ),
                const Text(
                  'Your bookings and reports',
                  style: TextStyle(color: muted),
                ),
                FutureBuilder<List<LabBooking>>(
                  future: _bookingsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(30),
                          child: CircularProgressIndicator(),
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return LabError(
                        message: snapshot.error.toString(),
                        retry: _refresh,
                      );
                    }
                    final bookings = snapshot.data!;
                    final completed = bookings
                        .where((booking) => booking.status == 'completed')
                        .toList();
                    final ongoing = bookings
                        .where(
                          (booking) => [
                            'pending',
                            'confirmed',
                            'processing',
                          ].contains(booking.status),
                        )
                        .toList();
                    final closed = bookings
                        .where(
                          (booking) => [
                            'declined',
                            'cancelled',
                          ].contains(booking.status),
                        )
                        .toList();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const LabHeading(
                          'Completed Tests',
                          Icons.check_circle_outline,
                        ),
                        if (completed.isEmpty)
                          const LabPanel(
                            child: Text('No completed reports yet.'),
                          ),
                        for (final booking in completed) _bookingCard(booking),
                        const LabHeading(
                          'Bookings / In Progress',
                          Icons.schedule,
                        ),
                        if (ongoing.isEmpty)
                          const LabPanel(
                            child: Text('No current lab bookings.'),
                          ),
                        for (final booking in ongoing) _bookingCard(booking),
                        if (closed.isNotEmpty)
                          const LabHeading(
                            'Closed Bookings',
                            Icons.event_busy_outlined,
                          ),
                        for (final booking in closed) _bookingCard(booking),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                LabAiInsights(
                  onOpenAssistant: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const AIAssistantPage()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
