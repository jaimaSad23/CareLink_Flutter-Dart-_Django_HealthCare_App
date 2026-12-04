part of '../authentication.dart';

class CareLinkAdminPage extends StatefulWidget {
  const CareLinkAdminPage({super.key});
  @override
  State<CareLinkAdminPage> createState() => _CareLinkAdminPageState();
}

class _CareLinkAdminPageState extends State<CareLinkAdminPage> {
  late Future<dynamic> _overview;
  @override
  void initState() {
    super.initState();
    _overview = _api.get('/api/admin/overview/');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('CareLink Administration'),
      actions: [
        IconButton(
          onPressed: () => signOut(context),
          tooltip: 'Log out',
          icon: const Icon(Icons.logout),
        ),
      ],
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Icon(
            Icons.admin_panel_settings_outlined,
            color: green,
            size: 60,
          ),
          const SizedBox(height: 12),
          Text(
            'Welcome, ${AuthSession.username ?? 'Administrator'}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: navy,
            ),
          ),
          const SizedBox(height: 20),
          FutureBuilder<dynamic>(
            future: _overview,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    Text(snapshot.error.toString()),
                    TextButton(
                      onPressed: () => setState(
                        () => _overview = _api.get('/api/admin/overview/'),
                      ),
                      child: const Text('Retry'),
                    ),
                  ],
                );
              }
              final counts = (snapshot.data as Map)['counts'] as Map;
              return Column(
                children: [
                  for (final e in counts.entries)
                    Card(
                      child: ListTile(
                        title: Text(e.key.toString().replaceAll('_', ' ')),
                        trailing: Text(
                          e.value.toString(),
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  if (counts.isEmpty)
                    const Text('No overview permissions assigned.'),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          _button('Open Django Administration', () async {
            try {
              final opened = await launchUrl(
                Uri.parse('${ApiConfig.baseUrl}/admin/'),
                mode: LaunchMode.externalApplication,
              );
              if (!opened && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not open administration.'),
                  ),
                );
              }
            } catch (_) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Could not open administration.'),
                  ),
                );
              }
            }
          }),
          const SizedBox(height: 8),
          const Text(
            'The web administration panel requires its own admin login. Access is governed by Django staff permissions.',
            textAlign: TextAlign.center,
            style: TextStyle(color: muted),
          ),
        ],
      ),
    ),
  );
}
