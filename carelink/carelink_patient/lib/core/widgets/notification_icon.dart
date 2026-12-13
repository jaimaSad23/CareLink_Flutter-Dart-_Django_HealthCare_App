import 'dart:async';

import 'package:flutter/material.dart';

import '../network/medication_api_client.dart';
import '../network/auth_session.dart';
import '../theme/carelink_colors.dart';
import 'admin_reply_card.dart';

class NotificationIcon extends StatefulWidget {
  const NotificationIcon({super.key, this.size = 26, this.width = 34});
  final double size, width;
  static void resetBadge() {
    _NotificationIconState._revision++;
    _NotificationIconState._reading = false;
    _NotificationIconState._count.value = 0;
  }

  @override
  State<NotificationIcon> createState() => _NotificationIconState();
}

class _NotificationIconState extends State<NotificationIcon>
    with WidgetsBindingObserver {
  static final _api = ApiClient();
  static const _path = '/api/patient/notifications/';
  static final _count = ValueNotifier<int>(0);
  static int _revision = 0;
  static bool _reading = false;
  static DateTime? _lastFetch;
  static int _lastGeneration = -1;
  Timer? _timer;

  static Future<Map<String, dynamic>> _fetch() async {
    final revision = ++_revision;
    final data = await _api.get(_path) as Map<String, dynamic>;
    if (revision == _revision && !_reading) {
      _count.value = data['unread_count'] as int;
    }
    return data;
  }

  /// Every screen has a bell; only ask the server when the count may be old.
  Future<void> _refresh({bool force = false}) async {
    if (_reading) return;
    final last = _lastFetch;
    if (!force &&
        _lastGeneration == AuthSession.generation &&
        last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 20)) {
      return;
    }
    _lastFetch = DateTime.now();
    _lastGeneration = AuthSession.generation;
    try {
      await _fetch();
    } catch (_) {
      /* Keep the last known count. */
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted &&
          ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        _refresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh(force: true);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _open() async {
    if (_reading) return;
    final epoch = AuthSession.generation;
    _reading = true;
    ++_revision;
    try {
      final data = await _api.get(_path) as Map<String, dynamic>;
      if (!mounted) return;
      final events = (data['notifications'] as List)
          .cast<Map<String, dynamic>>();
      _count.value = data['unread_count'] as int;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Notifications'),
          content: SizedBox(
            width: 420,
            height: events.isEmpty ? null : 360,
            child: events.isEmpty
                ? const Text('You have no notifications.')
                : ListView.separated(
                    shrinkWrap: true,
                    itemCount: events.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (_, index) {
                      final event = events[index];
                      final reply = '${event['id']}'.startsWith('reply:');
                      final link = event['meeting_link'] as String?;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          reply
                              ? Icons.forum_outlined
                              : event['unread'] == true
                              ? Icons.mark_email_unread
                              : Icons.notifications_none,
                          color: green,
                        ),
                        title: Text(event['title'] as String),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(event['message'] as String),
                            if (link != null && link.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: FilledButton.icon(
                                  onPressed: () =>
                                      AdminReplyCard.openLink(context, link),
                                  icon: const Icon(
                                    Icons.videocam_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Join video call'),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Mark all as read'),
            ),
          ],
        ),
      );
      if (!mounted || epoch != AuthSession.generation) return;
      final ids = events
          .where((e) => e['unread'] == true)
          .map((e) => e['id'] as String)
          .toList();
      if (ids.isNotEmpty) {
        final updated =
            await _api.postJson(_path, {'ids': ids}) as Map<String, dynamic>;
        _count.value = updated['unread_count'] as int;
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (epoch == AuthSession.generation) {
        _reading = false;
        if (mounted) _refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.width,
    height: 40,
    child: IconButton(
      tooltip: 'Notifications',
      padding: EdgeInsets.zero,
      onPressed: _open,
      icon: ValueListenableBuilder<int>(
        valueListenable: _count,
        builder: (_, count, _) => Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(
              Icons.notifications_none_rounded,
              color: navy,
              size: widget.size,
            ),
            if (count > 0)
              const Positioned(
                right: -1,
                top: -1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: danger,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox(width: 8, height: 8),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
