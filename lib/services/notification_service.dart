import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../screens/medication_alarm_screen.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;
  GlobalKey<NavigatorState>? _navigatorKey;

  void setNavigatorKey(GlobalKey<NavigatorState> key) {
    _navigatorKey = key;
  }

  Future<void> init() async {
    if (_initialized) return;

    tz.initializeTimeZones();
    final rawTimezoneName = await FlutterTimezone.getLocalTimezone();
    final timezoneName = switch (rawTimezoneName) {
      // Some Android devices still report the old IANA alias.
      'Asia/Saigon' => 'Asia/Ho_Chi_Minh',
      _ => rawTimezoneName,
    };

    try {
      tz.setLocalLocation(tz.getLocation(timezoneName));
    } catch (_) {
      // Never crash the app on startup if the device reports an unknown zone.
      tz.setLocalLocation(tz.UTC);
    }

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidInit,
      iOS: iosInit,
    );

    await _plugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        final payload = response.payload;
        if (payload != null && payload.startsWith('ALARM:')) {
          final parts = payload.substring(6).split('|');
          if (parts.length >= 2) {
            _navigatorKey?.currentState?.push(
              MaterialPageRoute(
                builder: (context) =>
                    MedicationAlarmScreen(medName: parts[0], dosage: parts[1]),
              ),
            );
          }
        }
      },
    );
    _initialized = true;
  }

  Future<void> requestPermissions({bool includeFullScreenIntent = false}) async {
    if (kIsWeb) return;

    if (defaultTargetPlatform == TargetPlatform.android) {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      // Yêu cầu quyền thông báo (Android 13+)
      await android?.requestNotificationsPermission();
      // Yêu cầu quyền báo thức chính xác (Android 12+)
      await android?.requestExactAlarmsPermission();
      if (includeFullScreenIntent) {
        await android?.requestFullScreenIntentPermission();
      }
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  Future<void> scheduleDailyMedicationReminder({
    required int notificationId,
    required String medName,
    required double dosageAmount,
    required String dosageUnit,
    required int hour,
    required int minute,
  }) async {
    if (!_initialized) {
      if (kDebugMode) {
        print(
          'NotificationService not initialized; calling init() automatically.',
        );
      }
      await init();
    }

    final scheduled = _nextInstanceOfTime(hour: hour, minute: minute);

    final androidDetails = AndroidNotificationDetails(
      'medication_reminders',
      'Nhắc nhở uống thuốc',
      channelDescription: 'Thông báo nhắc nhở uống thuốc hàng ngày',
      importance: Importance.max,
      priority: Priority.high,
      fullScreenIntent: true,
      category: AndroidNotificationCategory.alarm,
      playSound: true,
      enableVibration: true,
      vibrationPattern: Int64List.fromList([0, 1000, 500, 1000, 500, 1000]),
      ledColor: const Color(0xFF00C47E),
      ledOnMs: 1000,
      ledOffMs: 500,
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      categoryIdentifier: 'MED_ALARM',
    );
    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    String dosageStr = _formatDosage(dosageAmount);

    try {
      await _plugin.zonedSchedule(
        notificationId,
        'Nhắc uống thuốc',
        '$medName: $dosageStr $dosageUnit',
        scheduled,
        details,
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: 'ALARM:$medName|$dosageStr $dosageUnit',
      );
    } catch (e) {
      if (kDebugMode) print('Error scheduling notification: $e');
    }
  }

  String _formatDosage(double amount) {
    if (amount == amount.toInt()) {
      return amount.toInt().toString();
    }
    return amount.toString();
  }

  Future<void> cancel(int notificationId) async {
    await _plugin.cancel(notificationId);
  }

  tz.TZDateTime _nextInstanceOfTime({required int hour, required int minute}) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }
}
