import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// The cook timer's phone notification: it rings at the end time when the
/// app is in the background or the phone is locked (inside the app, the
/// timer's own alarm rings instead). Android and iOS only.
class TimerNotifications {
  TimerNotifications._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static const _id = 7001;

  static bool get supported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Shared with the daily meal reminders (one plugin, initialized once).
  static FlutterLocalNotificationsPlugin get plugin => _plugin;

  /// Called with a notification's route (its payload) when it is tapped.
  static void Function(String route)? onOpen;

  /// The route of the notification that launched the app, read once by the splash.
  static String? launchRoute;

  static Future<bool> ready() => _init();

  static Future<bool> _init() async {
    if (!supported) return false;
    if (_ready) return true;
    try {
      tz_data.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is asked when the first timer starts, not at launch.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (response) {
          final route = response.payload;
          if (route != null && route.startsWith('/')) onOpen?.call(route);
        },
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final route = launch?.notificationResponse?.payload;
      if ((launch?.didNotificationLaunchApp ?? false) && route != null && route.startsWith('/')) {
        launchRoute = route;
      }
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// Asks to show notifications (Android 13+ and iOS show a dialog the first
  /// time only). Called when a timer starts.
  static Future<void> askPermission() async {
    if (!await _init()) return;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      await _plugin
          .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, sound: true);
    } catch (_) {}
  }

  /// "الوقت خلص" at [at]. Exact when Android allows it, else as close as the
  /// system lets (Android 14+ only allows exact alarms after the user agrees).
  static Future<void> schedule(DateTime at, {String? dishName}) async {
    if (!await _init()) return;
    if (!at.isAfter(DateTime.now().add(const Duration(seconds: 1)))) return;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? true;
      await _plugin.zonedSchedule(
        id: _id,
        scheduledDate: tz.TZDateTime.from(at, tz.UTC),
        title: 'الوقت خلص! ⏰',
        body: dishName == null ? 'ارجع بص على الأكل' : 'ارجع بص على ${dishName.trim()}',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'cook_timer',
            'منبه الطبخ',
            channelDescription: 'بيرن لما وقت خطوة الطبخ يخلص',
            importance: Importance.max,
            priority: Priority.high,
            category: AndroidNotificationCategory.alarm,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            playSound: true,
            enableVibration: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBanner: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.active,
          ),
        ),
        androidScheduleMode:
            exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (_) {
      // No notification: the in-app alarm still rings when the app is open.
    }
  }

  static Future<void> cancel() async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: _id);
    } catch (_) {}
  }
}
