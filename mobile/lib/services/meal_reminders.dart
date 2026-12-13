import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import '../models/dish.dart';
import '../state/plan_state.dart';
import 'timer_notifications.dart';

/// "تذكير الأكل": a daily "نتغدى إيه النهارده؟" at lunch and dinner time.
/// Scheduled on the phone (no server, no cost). Off until the user turns it on.
class ReminderSettings {
  const ReminderSettings({
    this.enabled = false,
    this.lunch = const TimeOfDay(hour: 13, minute: 30),
    this.dinner = const TimeOfDay(hour: 20, minute: 0),
    this.loaded = false,
    this.offerDismissed = false,
  });

  final bool enabled;
  final TimeOfDay lunch;
  final TimeOfDay dinner;

  /// False until read from the phone, so nothing is cancelled by mistake at launch.
  final bool loaded;

  /// The "فكّرني كل يوم" card on وصفاتي was closed.
  final bool offerDismissed;

  TimeOfDay timeOf(Meal meal) => meal == Meal.dinner ? dinner : lunch;

  ReminderSettings copyWith({bool? enabled, TimeOfDay? lunch, TimeOfDay? dinner, bool? offerDismissed}) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        lunch: lunch ?? this.lunch,
        dinner: dinner ?? this.dinner,
        loaded: true,
        offerDismissed: offerDismissed ?? this.offerDismissed,
      );
}

/// "١:٣٠ الضهر"، "٨:٠٠ بالليل".
String reminderTimeLabel(TimeOfDay t) {
  const digits = '٠١٢٣٤٥٦٧٨٩';
  String ar(String s) => s.replaceAllMapped(RegExp('[0-9]'), (m) => digits[int.parse(m[0]!)]);
  final h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final part = t.hour < 12
      ? 'الصبح'
      : t.hour < 16
          ? 'الضهر'
          : t.hour < 19
              ? 'العصر'
              : 'بالليل';
  return '${ar('$h12:${t.minute.toString().padLeft(2, '0')}')} $part';
}

class ReminderNotifier extends Notifier<ReminderSettings> {
  static const _onKey = 'reminder_on';
  static const _lunchKey = 'reminder_lunch';
  static const _dinnerKey = 'reminder_dinner';
  static const _offerKey = 'reminder_offer_dismissed';

  @override
  ReminderSettings build() {
    _load();
    return const ReminderSettings();
  }

  static TimeOfDay? _time(int? minutes) =>
      minutes == null ? null : TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60);

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = state.copyWith(
      enabled: prefs.getBool(_onKey) ?? false,
      lunch: _time(prefs.getInt(_lunchKey)),
      dinner: _time(prefs.getInt(_dinnerKey)),
      offerDismissed: prefs.getBool(_offerKey) ?? false,
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_onKey, state.enabled);
    await prefs.setInt(_lunchKey, state.lunch.hour * 60 + state.lunch.minute);
    await prefs.setInt(_dinnerKey, state.dinner.hour * 60 + state.dinner.minute);
    await prefs.setBool(_offerKey, state.offerDismissed);
  }

  /// Turning on asks for the notification permission first (Android 13+).
  Future<void> setEnabled(bool on) async {
    if (on) await TimerNotifications.askPermission();
    state = state.copyWith(enabled: on, offerDismissed: on ? true : null);
    await _save();
  }

  Future<void> setTime(Meal meal, TimeOfDay time) async {
    state = meal == Meal.dinner ? state.copyWith(dinner: time) : state.copyWith(lunch: time);
    await _save();
  }

  Future<void> dismissOffer() async {
    state = state.copyWith(offerDismissed: true);
    await _save();
  }
}

final remindersProvider = NotifierProvider<ReminderNotifier, ReminderSettings>(ReminderNotifier.new);

/// Keeps the scheduled reminders in step with the settings and the weekly plan.
/// Watched once by the app, so it also renews the week each time the app opens.
final reminderSyncProvider = Provider<void>((ref) {
  final settings = ref.watch(remindersProvider);
  final plan = ref.watch(planProvider);
  if (!settings.loaded) return;
  MealReminders._schedule(settings, plan);
});

class MealReminders {
  MealReminders._();

  static const _firstId = 7100;

  /// Days with their own reminder (the plan's dish names can show in them);
  /// after that one daily reminder per meal repeats with no end.
  static const _days = kPlanDays;

  static Timer? _debounce;

  static void _schedule(ReminderSettings settings, WeekPlan plan) {
    if (!TimerNotifications.supported) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () => _apply(settings, plan));
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'meal_reminders',
      'تذكير الأكل',
      channelDescription: 'تذكير بالغدا والعشا كل يوم',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(presentAlert: true, presentBanner: true, presentSound: true),
  );

  static Future<void> _apply(ReminderSettings settings, WeekPlan plan) async {
    if (!await TimerNotifications.ready()) return;
    final plugin = TimerNotifications.plugin;
    try {
      for (var id = _firstId; id < _firstId + (_days + 1) * 2; id++) {
        await plugin.cancel(id: id);
      }
      if (!settings.enabled) return;

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      const meals = [Meal.lunch, Meal.dinner];
      for (var day = 0; day <= _days; day++) {
        for (var m = 0; m < meals.length; m++) {
          final meal = meals[m];
          final time = settings.timeOf(meal);
          final at = DateTime(today.year, today.month, today.day + day, time.hour, time.minute);
          if (!at.isAfter(now)) continue;
          final repeat = day == _days; // the last one repeats every day after the week
          final planned = repeat ? const <PlanEntry>[] : plan.on(at, meal);
          final (title, body) = _text(meal, planned);
          await plugin.zonedSchedule(
            id: _firstId + day * 2 + m,
            scheduledDate: tz.TZDateTime.from(at, tz.UTC),
            title: title,
            body: body,
            payload: planned.isEmpty ? '/' : '/plan',
            notificationDetails: _details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: repeat ? DateTimeComponents.time : null,
          );
        }
      }
    } catch (_) {
      // No reminders on this phone; nothing else depends on them.
    }
  }

  static (String, String) _text(Meal meal, List<PlanEntry> planned) {
    final lunch = meal == Meal.lunch;
    if (planned.isNotEmpty) {
      final names = planned.map((e) => e.dish.name).join(' و');
      return (lunch ? 'غدا النهارده: $names 😋' : 'عشا النهارده: $names 😋', 'في خطة الأسبوع. يلا نبدأ؟');
    }
    return (
      lunch ? 'نتغدى إيه النهارده؟ 🍲' : 'نتعشى إيه النهارده؟ 🌙',
      'قولنا عندك إيه في المطبخ ونقترح عليك أكلة',
    );
  }
}
