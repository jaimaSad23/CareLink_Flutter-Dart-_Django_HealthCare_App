import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../domain/medicine.dart';
import '../../../core/network/auth_session.dart';

/// Android phone notifications; no server-side dosing advice or automatic dose inference.
/// Finite courses and future start dates are scheduled for at most the next 30 days.
/// Refresh by reopening Your Medication. Ongoing courses already started repeat daily.
class ReminderService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _initializing;
  static bool _ready = false;
  static const _prefix = 'carelink-medication:';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'medicine_reminders',
      'Medicine reminders',
      channelDescription: 'Patient-confirmed medication reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static Future<bool> init() {
    if (_ready) return Future.value(true);
    return _initializing ??= _initialize().whenComplete(() {
      _initializing = null;
    });
  }

  static Future<bool> _initialize() async {
    try {
      tz_data.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
        ),
      );
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null &&
          await android.requestNotificationsPermission() == false) {
        return false;
      }
      _ready = true;
      return true;
    } catch (error) {
      debugPrint('Medication notifications unavailable: ${error.runtimeType}');
      return false;
    }
  }

  static Future<void> clearAccountReminders() async {
    try {
      if (!_ready) {
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings('@mipmap/ic_launcher'),
            iOS: DarwinInitializationSettings(
              requestAlertPermission: false,
              requestBadgePermission: false,
              requestSoundPermission: false,
            ),
          ),
        );
      }
      for (final item in await _plugin.pendingNotificationRequests()) {
        if (item.payload?.startsWith(_prefix) ?? false) {
          await _plugin.cancel(id: item.id);
        }
      }
    } catch (_) {
      /* Notifications may be unavailable. */
    }
  }

  static Future<bool> syncAll(List<Medicine> medicines) async {
    final epoch = AuthSession.generation;
    if (!await init() ||
        epoch != AuthSession.generation ||
        AuthSession.role != 'patient') {
      return false;
    }
    try {
      // Never cancel notifications owned by other CareLink features.
      for (final item in await _plugin.pendingNotificationRequests()) {
        if (item.payload?.startsWith(_prefix) ?? false) {
          await _plugin.cancel(id: item.id);
        }
      }
      var success = true;
      for (final medicine in medicines) {
        if (epoch != AuthSession.generation ||
            !await _schedule(medicine, epoch)) {
          success = false;
        }
      }
      return success;
    } catch (error) {
      debugPrint('Medication reminder sync failed: ${error.runtimeType}');
      return false;
    }
  }

  static Future<bool> scheduleForMedicine(Medicine medicine) async {
    final epoch = AuthSession.generation;
    if (!await init() ||
        epoch != AuthSession.generation ||
        AuthSession.role != 'patient') {
      return false;
    }
    if (medicine.id == null) return false;
    if (!await cancelForMedicine(medicine.id!)) return false;
    return _schedule(medicine, epoch);
  }

  static Future<bool> cancelForMedicine(int medicineId) async {
    if (!await init()) return false;
    try {
      for (final item in await _plugin.pendingNotificationRequests()) {
        if (item.payload == '$_prefix$medicineId') {
          await _plugin.cancel(id: item.id);
        }
      }
      return true;
    } catch (error) {
      debugPrint(
        'Medication reminder cancellation failed: ${error.runtimeType}',
      );
      return false;
    }
  }

  static Future<bool> _schedule(Medicine medicine, int epoch) async {
    if (epoch != AuthSession.generation || AuthSession.role != 'patient') {
      return false;
    }
    if (medicine.id == null) return false;
    if (!medicine.reminderEnabled || !medicine.isActive || medicine.hasEnded) {
      return true;
    }
    try {
      final now = tz.TZDateTime.now(tz.local);
      final today = tz.TZDateTime(tz.local, now.year, now.month, now.day);
      final start = DateTime.tryParse(medicine.startDate ?? '');
      final end = DateTime.tryParse(medicine.endDate ?? '');
      final startDay = start == null
          ? today
          : tz.TZDateTime(tz.local, start.year, start.month, start.day);
      final endDay = end == null
          ? null
          : tz.TZDateTime(tz.local, end.year, end.month, end.day);
      final interval = medicine.confirmedIntervalDays;
      if (interval == null) {
        return false; // a legacy/unconfirmed schedule must be reviewed first
      }
      final recurring =
          interval == 1 && endDay == null && !startDay.isAfter(today);
      for (var i = 0; i < medicine.doses.length; i++) {
        final dose = medicine.doses[i];
        for (var day = 0; day < (recurring ? 2 : 30); day++) {
          final at = tz.TZDateTime(
            tz.local,
            today.year,
            today.month,
            today.day + day,
            dose.hour,
            dose.minute,
          );
          final date = tz.TZDateTime(tz.local, at.year, at.month, at.day);
          if (date.isBefore(startDay) ||
              (endDay != null && date.isAfter(endDay)) ||
              !at.isAfter(now)) {
            continue;
          }
          final daysSinceStart = DateTime.utc(date.year, date.month, date.day)
              .difference(
                DateTime.utc(startDay.year, startDay.month, startDay.day),
              )
              .inDays;
          if (daysSinceStart % interval != 0) continue;
          // Stable IDs scoped to each medicine and dose; reserved range for this feature.
          final id = 100000000 + medicine.id! * 200 + day * 6 + i;
          if (epoch != AuthSession.generation) return false;
          await _plugin.zonedSchedule(
            id: id,
            title: 'CareLink medication reminder',
            body: 'Check your confirmed medication schedule.', // no medical details on lock screen
            scheduledDate: at,
            notificationDetails: _details,
            payload: '$_prefix${medicine.id}',
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: recurring ? DateTimeComponents.time : null,
          );
          if (epoch != AuthSession.generation) {
            await _plugin.cancel(id: id);
            return false;
          }
          if (recurring) break;
        }
      }
      return true;
    } catch (error) {
      debugPrint('Medication scheduling failed: ${error.runtimeType}');
      return false;
    }
  }
}
