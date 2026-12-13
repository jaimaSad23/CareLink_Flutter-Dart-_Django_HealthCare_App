import '../../../../core/utils/local_greeting.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/network/auth_actions.dart';
import '../../../../core/network/auth_session.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/carelink_colors.dart';
import '../../../../core/widgets/carelink_ui.dart';
import '../../../../core/widgets/post_login_background.dart';
import '../../data/admin_api_service.dart';
import '../widgets/admin_charts.dart';
import '../widgets/admin_resource_tab.dart';
import '../widgets/admin_management_tab.dart';

/// Administrator workspace: live overview plus management of every patient-facing
/// feature (appointments, lab bookings, medicine orders, doctors, medicines, patients).
class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminSection {
  const _AdminSection(this.label, this.icon, this.selectedIcon);
  final String label;
  final IconData icon, selectedIcon;
}

const _sections = [
  _AdminSection(
    'Overview',
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
  ),
  _AdminSection(
    'Appointments',
    Icons.event_note_outlined,
    Icons.event_note_rounded,
  ),
  _AdminSection('Lab bookings', Icons.biotech_outlined, Icons.biotech_rounded),
  _AdminSection(
    'Orders',
    Icons.local_shipping_outlined,
    Icons.local_shipping_rounded,
  ),
  _AdminSection(
    'Doctors',
    Icons.medical_services_outlined,
    Icons.medical_services_rounded,
  ),
  _AdminSection(
    'Medicines',
    Icons.medication_outlined,
    Icons.medication_rounded,
  ),
  _AdminSection('Patients', Icons.groups_outlined, Icons.groups_rounded),
  _AdminSection('Manage data', Icons.edit_note_outlined, Icons.edit_note_rounded),
];

class _AdminDashboardPageState extends State<AdminDashboardPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(
    length: _sections.length,
    vsync: this,
  );
  final _api = AdminApiService();
  String? _managementResource;
  int _managementRevision = 0;
  int _catalogueRevision = 0;

  void _managementChanged() {
    setState(() { _catalogueRevision++; _overview = _api.dashboard(); });
  }

  void _manage(String resource) {
    setState(() { _managementResource = resource; _managementRevision++; });
    _go(_sections.length - 1);
  }
  late Future<Map<String, dynamic>> _overview = _api.dashboard();

  @override
  void initState() {
    super.initState();
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _refreshOverview() => setState(() => _overview = _api.dashboard());

  void _go(int index) => _tabs.animateTo(index);

  Future<void> _openDjangoAdmin() async {
    try {
      final opened = await launchUrl(
        Uri.parse('${ApiConfig.baseUrl}/portal/'),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _snack('Could not open the admin portal.');
    } catch (_) {
      if (mounted) _snack('Could not open the admin portal.');
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Widget _content() => TabBarView(
    controller: _tabs,
    physics: const NeverScrollableScrollPhysics(),
    children: [
      _OverviewTab(
        future: _overview,
        onRefresh: _refreshOverview,
        onOpenSection: _go,
        onOpenDjango: _openDjangoAdmin,
      ),
      AdminResourceTab(
        kind: AdminResourceKind.appointments,
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminResourceTab(
        key: ValueKey('labBookings-$_catalogueRevision'),
        kind: AdminResourceKind.labBookings,
        onManage: () => _manage('lab-tests'),
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminResourceTab(
        kind: AdminResourceKind.orders,
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminResourceTab(
        key: ValueKey('doctors-$_catalogueRevision'),
        kind: AdminResourceKind.doctors,
        onManage: () => _manage('doctors'),
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminResourceTab(
        key: ValueKey('medicines-$_catalogueRevision'),
        kind: AdminResourceKind.medicines,
        onManage: () => _manage('medicines'),
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminResourceTab(
        key: ValueKey('patients-$_catalogueRevision'),
        kind: AdminResourceKind.patients,
        onManage: () => _manage('patients'),
        api: _api,
        onChanged: _refreshOverview,
      ),
      AdminManagementTab(key: ValueKey(_managementRevision), api: _api, initialResource: _managementResource, onChanged: _managementChanged),
    ],
  );

  PreferredSizeWidget _appBar(bool wide) => AppBar(
    backgroundColor: Colors.white.withValues(alpha: .86),
    titleSpacing: wide ? 20 : 12,
    title: Row(
      children: [
        Image.asset(
          'assets/images/carelink_logo.png',
          height: 30,
          width: 110,
          fit: BoxFit.contain,
          alignment: Alignment.centerLeft,
          errorBuilder: (_, _, _) => const Text('CareLink'),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            gradient: brandGradient,
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            'ADMIN',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ),
      ],
    ),
    actions: [
      IconButton(
        tooltip: 'Open admin portal (replies & reports)',
        onPressed: _openDjangoAdmin,
        icon: const Icon(Icons.open_in_new_rounded),
      ),
      IconButton(
        tooltip: 'Log out',
        onPressed: () => signOut(context),
        icon: const Icon(Icons.logout_rounded),
      ),
      const SizedBox(width: 6),
    ],
    bottom: wide
        ? null
        : TabBar(
            controller: _tabs,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            dividerColor: Colors.transparent,
            tabs: [
              for (final s in _sections)
                Tab(height: 44, icon: null, text: s.label),
            ],
          ),
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      return Scaffold(
        backgroundColor: Colors.transparent,
        appBar: _appBar(wide),
        body: PostLoginBackground(
          child: wide
              ? Row(
                  children: [
                    Container(
                      margin: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xF2F8FFFB), Color(0xD6D7F4E6)]),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: elevatedShadow(.6),
                      ),
                      child: NavigationRail(
                        extended: constraints.maxWidth >= 1200,
                        minExtendedWidth: 210,
                        selectedIndex: _tabs.index,
                        onDestinationSelected: _go,
                        labelType: constraints.maxWidth >= 1200
                            ? NavigationRailLabelType.none
                            : NavigationRailLabelType.all,
                        destinations: [
                          for (final s in _sections)
                            NavigationRailDestination(
                              icon: Icon(s.icon),
                              selectedIcon: Icon(s.selectedIcon),
                              label: Text(s.label),
                            ),
                        ],
                      ),
                    ),
                    Expanded(child: _content()),
                  ],
                )
              : _content(),
        ),
      );
    },
  );
}

// ---------------------------------------------------------------- overview

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.future,
    required this.onRefresh,
    required this.onOpenSection,
    required this.onOpenDjango,
  });

  final Future<Map<String, dynamic>> future;
  final VoidCallback onRefresh;
  final ValueChanged<int> onOpenSection;
  final VoidCallback onOpenDjango;

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: future,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snap.hasError || snap.data == null) {
        return Center(
          child: EmptyState(
            icon: Icons.cloud_off_rounded,
            title: 'Could not load the dashboard',
            message: snap.error?.toString(),
            actionLabel: 'Retry',
            onAction: onRefresh,
          ),
        );
      }
      return RefreshIndicator(
        onRefresh: () async => onRefresh(),
        child: _OverviewBody(
          data: snap.data!,
          onOpenSection: onOpenSection,
          onRefresh: onRefresh,
          onOpenDjango: onOpenDjango,
        ),
      );
    },
  );
}

class _Kpi {
  const _Kpi(
    this.label,
    this.value,
    this.icon,
    this.color, {
    this.hint,
    this.section,
  });
  final String label, value;
  final IconData icon;
  final Color color;
  final String? hint;
  final int? section;
}

class _OverviewBody extends StatelessWidget {
  const _OverviewBody({
    required this.data,
    required this.onOpenSection,
    required this.onRefresh,
    required this.onOpenDjango,
  });

  final Map<String, dynamic> data;
  final ValueChanged<int> onOpenSection;
  final VoidCallback onRefresh;
  final VoidCallback onOpenDjango;

  Map<String, dynamic> get kpis =>
      Map<String, dynamic>.from(data['kpis'] as Map? ?? {});
  Map<String, dynamic> get sections =>
      Map<String, dynamic>.from(data['sections'] as Map? ?? {});
  Map<String, dynamic> get recent =>
      Map<String, dynamic>.from(data['recent'] as Map? ?? {});

  static const _blue = Color(0xFF1C7ED6);
  static const _amber = Color(0xFFC98A12);
  static const _violet = Color(0xFF7048E8);
  static const _rose = Color(0xFFE8590C);

  String _n(String key) => kpis[key]?.toString() ?? '—';

  List<_Kpi> _kpis() => [
    if (kpis.containsKey('patients'))
      _Kpi(
        'Patients',
        _n('patients'),
        Icons.groups_rounded,
        green,
        hint: '+${_n('new_patients_7d')} this week',
        section: 6,
      ),
    if (kpis.containsKey('doctors_active'))
      _Kpi(
        'Active doctors',
        _n('doctors_active'),
        Icons.medical_services_rounded,
        _blue,
        hint: '${_n('doctors_total')} listed',
        section: 4,
      ),
    if (kpis.containsKey('appointments_total'))
      _Kpi(
        'Appointments',
        _n('appointments_total'),
        Icons.event_available_rounded,
        _violet,
        hint:
            '${_n('appointments_pending')} pending • ${_n('appointments_today')} today',
        section: 1,
      ),
    if (kpis.containsKey('lab_bookings_total'))
      _Kpi(
        'Lab bookings',
        _n('lab_bookings_total'),
        Icons.biotech_rounded,
        _amber,
        hint:
            '${_n('lab_pending')} pending • ${_n('lab_in_progress')} in progress',
        section: 2,
      ),
    if (kpis.containsKey('orders_total'))
      _Kpi(
        'Medicine orders',
        _n('orders_total'),
        Icons.local_shipping_rounded,
        _rose,
        hint: '${_n('orders_open')} open',
        section: 3,
      ),
    if (kpis.containsKey('payments_recorded'))
      _Kpi(
        'Payments recorded',
        '৳${_n('payments_recorded')}',
        Icons.account_balance_wallet_rounded,
        deepMint,
        hint: 'Lab ৳${_n('lab_revenue')} • Orders ৳${_n('order_revenue')}',
      ),
    if (kpis.containsKey('medicines_total'))
      _Kpi(
        'Medicines',
        _n('medicines_total'),
        Icons.medication_rounded,
        green,
        hint: '${_n('medicines_out_of_stock')} out of stock',
        section: 5,
      ),
    if (kpis.containsKey('ai_sessions'))
      _Kpi(
        'AI conversations',
        _n('ai_sessions'),
        Icons.smart_toy_rounded,
        _violet,
        hint: '${_n('ai_messages_7d')} questions this week',
      ),
  ];

  Widget _hero(BuildContext context) {
    final greeting = localGreeting();
    final updated = DateTime.tryParse(data['generated_at']?.toString() ?? '')
        ?.toLocal();
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: heroGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: elevatedShadow(1.4),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$greeting,',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  data['display_name']?.toString() ??
                      AuthSession.username ??
                      'Administrator',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  updated == null
                      ? 'CareLink operations overview'
                      : 'Live overview • updated ${TimeOfDay.fromDateTime(updated).format(context)}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .75),
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _HeroButton(
                      icon: Icons.refresh_rounded,
                      label: 'Refresh',
                      onTap: onRefresh,
                    ),
                    _HeroButton(
                      icon: Icons.admin_panel_settings_rounded,
                      label: 'Admin portal',
                      onTap: onOpenDjango,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 74,
            height: 74,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .14),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: .25)),
            ),
            child: const Icon(
              Icons.monitor_heart_rounded,
              color: Colors.white,
              size: 38,
            ),
          ),
        ],
      ),
    );
  }

  Widget _alerts() {
    final alerts = (data['alerts'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    if (alerts.isEmpty) {
      return const GlassCard(
        child: Row(
          children: [
            IconBadge(icon: Icons.verified_rounded, size: 38),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                'All clear — nothing needs your attention right now.',
                style: TextStyle(color: navy, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }
    const sectionIndex = {
      'appointments': 1,
      'labs': 2,
      'orders': 3,
      'medicines': 5,
    };
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
            title: 'Needs attention',
            icon: Icons.notifications_active_rounded,
          ),
          const SizedBox(height: 6),
          for (final alert in alerts)
            ListTile(
              dense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(
                alert['level'] == 'warning'
                    ? Icons.error_outline_rounded
                    : Icons.info_outline_rounded,
                color: alert['level'] == 'warning' ? _amber : _blue,
              ),
              title: Text(alert['message'].toString()),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: sectionIndex[alert['section']] == null
                  ? null
                  : () => onOpenSection(sectionIndex[alert['section']]!),
            ),
        ],
      ),
    );
  }

  Widget _trend() {
    final trend = (data['trend'] as List? ?? const [])
        .whereType<Map>()
        .toList();
    double v(Map row, String key) => (row[key] as num?)?.toDouble() ?? 0.0;
    final labels = [
      for (final row in trend)
        () {
          final date = DateTime.tryParse(row['date'].toString());
          return date == null ? '' : '${date.day}/${date.month}';
        }(),
    ];
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionTitle(
            title: 'Activity — last 14 days',
            subtitle: 'New bookings and orders per day',
            icon: Icons.insights_rounded,
          ),
          const SizedBox(height: 16),
          TrendChart(
            labels: labels,
            series: [
              if (kpis.containsKey('appointments_total'))
                ChartSeries('Appointments', _violet, [
                  for (final r in trend) v(r, 'appointments'),
                ]),
              if (kpis.containsKey('lab_bookings_total'))
                ChartSeries('Lab bookings', _amber, [
                  for (final r in trend) v(r, 'lab_bookings'),
                ]),
              if (kpis.containsKey('orders_total'))
                ChartSeries('Orders', green, [
                  for (final r in trend) v(r, 'orders'),
                ]),
            ],
          ),
        ],
      ),
    );
  }

  Widget _donut(String title, IconData icon, Map? counts, int section) {
    if (counts == null) return const SizedBox.shrink();
    final entries = counts.entries.toList();
    String label(String key) => key[0].toUpperCase() + key.substring(1);
    return GlassCard(
      onTap: () => onOpenSection(section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title: title, icon: icon),
          const SizedBox(height: 14),
          DonutChart(
            values: [for (final e in entries) (e.value as num).toDouble()],
            labels: [for (final e in entries) label(e.key.toString())],
            colors: [
              for (final e in entries) StatusPill.colorFor(e.key.toString()),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ranked(
    String title,
    IconData icon,
    List? rows,
    String labelKey,
    String valueKey,
    Color color,
  ) {
    if (rows == null) return const SizedBox.shrink();
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionTitle(title: title, icon: icon),
          const SizedBox(height: 8),
          RankedBars(
            color: color,
            items: [
              for (final row in rows.whereType<Map>())
                (
                  row[labelKey]?.toString() ?? '—',
                  (row[valueKey] as num?)?.toDouble() ?? 0.0,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _recent() {
    final tabs = <(String, List<Map>, int)>[
      if (recent['appointments'] is List)
        (
          'Appointments',
          (recent['appointments'] as List).whereType<Map>().toList(),
          1,
        ),
      if (recent['lab_bookings'] is List)
        (
          'Lab bookings',
          (recent['lab_bookings'] as List).whereType<Map>().toList(),
          2,
        ),
      if (recent['orders'] is List)
        ('Orders', (recent['orders'] as List).whereType<Map>().toList(), 3),
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();
    return GlassCard(
      child: DefaultTabController(
        length: tabs.length,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SectionTitle(
              title: 'Recent activity',
              icon: Icons.history_rounded,
            ),
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: Colors.transparent,
              tabs: [for (final t in tabs) Tab(text: t.$1)],
            ),
            SizedBox(
              height: 330,
              child: TabBarView(
                children: [
                  for (final t in tabs)
                    t.$2.isEmpty
                        ? const Center(
                            child: Text(
                              'Nothing yet',
                              style: TextStyle(color: muted),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(top: 6),
                            itemCount: t.$2.length + 1,
                            separatorBuilder: (_, _) =>
                                const Divider(height: 1),
                            itemBuilder: (context, i) => i == t.$2.length
                                ? TextButton(
                                    onPressed: () => onOpenSection(t.$3),
                                    child: Text(
                                      'Manage all ${t.$1.toLowerCase()}',
                                    ),
                                  )
                                : _RecentTile(row: t.$2[i], kind: t.$3),
                          ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kpiCards = _kpis();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= 1100
            ? 4
            : width >= 700
            ? 3
            : 2;
        final gap = 12.0;
        final tile = (width - 32 - gap * (columns - 1)) / columns;
        final twoUp = width >= 900;
        Widget pair(Widget a, Widget b) => twoUp
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: a),
                  const SizedBox(width: 12),
                  Expanded(child: b),
                ],
              )
            : Column(children: [a, const SizedBox(height: 12), b]);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _hero(context),
            const SizedBox(height: 14),
            _alerts(),
            const SizedBox(height: 14),
            Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final k in kpiCards)
                  SizedBox(
                    width: tile,
                    child: _KpiCard(
                      kpi: k,
                      onTap: k.section == null
                          ? null
                          : () => onOpenSection(k.section!),
                    ),
                  ),
              ],
            ),
            if (kpiCards.isEmpty)
              const GlassCard(
                child: Text(
                  'Your administrator account has no CareLink permissions yet. Ask a superuser to grant view permissions in Django administration.',
                  style: TextStyle(color: muted),
                ),
              ),
            const SizedBox(height: 14),
            _trend(),
            const SizedBox(height: 14),
            pair(
              _donut(
                'Appointment status',
                Icons.event_note_rounded,
                sections['appointment_status'] as Map?,
                1,
              ),
              _donut(
                'Lab booking status',
                Icons.biotech_rounded,
                sections['lab_status'] as Map?,
                2,
              ),
            ),
            const SizedBox(height: 12),
            pair(
              _donut(
                'Order status',
                Icons.local_shipping_rounded,
                sections['order_status'] as Map?,
                3,
              ),
              _ranked(
                'Most booked specialties',
                Icons.star_rounded,
                sections['top_specialties'] as List?,
                'doctor__specialty',
                'appointments',
                _violet,
              ),
            ),
            const SizedBox(height: 12),
            pair(
              _ranked(
                'Most booked lab tests',
                Icons.science_rounded,
                sections['top_tests'] as List?,
                'slot__offering__test__name',
                'bookings',
                _amber,
              ),
              _ranked(
                'Doctors by specialty',
                Icons.medical_services_rounded,
                sections['specialties'] as List?,
                'specialty',
                'doctors',
                _blue,
              ),
            ),
            const SizedBox(height: 12),
            _recent(),
          ],
        );
      },
    );
  }
}

class _HeroButton extends StatelessWidget {
  const _HeroButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: .16),
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 17),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({required this.kpi, this.onTap});
  final _Kpi kpi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GlassCard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconBadge(icon: kpi.icon, color: kpi.color, size: 38, filled: true),
            const Spacer(),
            if (onTap != null)
              const Icon(Icons.arrow_outward_rounded, size: 18, color: muted),
          ],
        ),
        const SizedBox(height: 12),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            kpi.value,
            style: const TextStyle(
              color: navy,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              letterSpacing: -.5,
            ),
          ),
        ),
        Text(
          kpi.label,
          style: const TextStyle(
            color: navy,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        if (kpi.hint != null) ...[
          const SizedBox(height: 2),
          Text(
            kpi.hint!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: muted, fontSize: 11.5),
          ),
        ],
      ],
    ),
  );
}

class _RecentTile extends StatelessWidget {
  const _RecentTile({required this.row, required this.kind});
  final Map row;
  final int kind;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, String title, String subtitle) = switch (kind) {
      1 => (
        Icons.event_note_rounded,
        '${row['patient']} → ${row['doctor']}',
        '${row['specialty']} • ${row['date'] ?? row['day']} ${row['time']?.toString().substring(0, 5) ?? ''}',
      ),
      2 => (
        Icons.biotech_rounded,
        '${row['patient']} • ${row['test']}',
        '${row['center']} • ৳${row['fee']}',
      ),
      _ => (
        Icons.local_shipping_rounded,
        'Order #${row['id']} • ${row['patient']}',
        '${row['item_count']} item(s) • ৳${row['total']}',
      ),
    };
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: IconBadge(icon: icon, size: 38),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: StatusPill(label: row['status']?.toString() ?? ''),
    );
  }
}
