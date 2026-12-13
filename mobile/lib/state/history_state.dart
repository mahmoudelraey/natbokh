import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import 'session_state.dart';

/// "أكلاتي": dishes the user cooked in the last two weeks (newest first).
/// Empty when not logged in.
final historyProvider = FutureProvider<List<CookedItem>>((ref) async {
  final session = ref.watch(sessionProvider);
  if (session == null) return const [];
  try {
    return await ref.read(apiClientProvider).fetchCooked(session.token);
  } on UnauthorizedApiException {
    await ref.read(sessionProvider.notifier).expired();
    return const [];
  }
});

/// One day in the history list.
class HistoryDay {
  const HistoryDay(this.date, this.items);

  /// Midnight, local time.
  final DateTime date;
  final List<CookedItem> items;
}

/// "الأسبوع ده" or "الأسبوع اللي فات".
class HistoryWeek {
  const HistoryWeek(this.title, this.start, this.days);

  final String title;

  /// Saturday, midnight (the week in Egypt starts on Saturday).
  final DateTime start;

  /// Days that have dishes, newest first.
  final List<HistoryDay> days;

  int get count => days.fold(0, (sum, d) => sum + d.items.length);
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// Saturday of the week that contains [t].
DateTime weekStart(DateTime t) {
  final d = _day(t);
  // DateTime.weekday: Monday = 1 … Saturday = 6, Sunday = 7.
  final back = (d.weekday - DateTime.saturday) % 7;
  return DateTime(d.year, d.month, d.day - back);
}

/// This week and last week (Saturday to Friday), each with its days newest first.
/// Older dishes are left out.
List<HistoryWeek> groupHistory(List<CookedItem> items, DateTime now) {
  final thisWeek = weekStart(now);
  final lastWeek = DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7);

  List<HistoryDay> daysBetween(DateTime from, DateTime to) {
    final byDay = <DateTime, List<CookedItem>>{};
    for (final item in items) {
      final t = item.cookedAt;
      if (t.isBefore(from) || !t.isBefore(to)) continue;
      byDay.putIfAbsent(_day(t), () => []).add(item);
    }
    final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
    return [
      for (final d in days)
        HistoryDay(d, byDay[d]!..sort((a, b) => b.cookedAt.compareTo(a.cookedAt))),
    ];
  }

  final nextWeek = DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7);
  return [
    HistoryWeek('الأسبوع ده', thisWeek, daysBetween(thisWeek, nextWeek)),
    HistoryWeek('الأسبوع اللي فات', lastWeek, daysBetween(lastWeek, thisWeek)),
  ];
}

const _weekdays = {
  DateTime.saturday: 'السبت',
  DateTime.sunday: 'الحد',
  DateTime.monday: 'الاتنين',
  DateTime.tuesday: 'التلات',
  DateTime.wednesday: 'الأربع',
  DateTime.thursday: 'الخميس',
  DateTime.friday: 'الجمعة',
};

/// "النهارده"، "امبارح"، or the weekday name.
String dayLabel(DateTime day, DateTime now) {
  final today = _day(now);
  final d = _day(day);
  if (d == today) return 'النهارده';
  if (d == DateTime(today.year, today.month, today.day - 1)) return 'امبارح';
  return _weekdays[d.weekday]!;
}

/// Days in a row with at least one cook, up to today. A day not cooked yet today
/// doesn't break it: the count then ends yesterday. 0 when the last cook was earlier.
/// The server keeps about two weeks, so longer streaks show as that.
int cookingStreak(List<CookedItem> items, DateTime now) {
  final days = {for (final i in items) _day(i.cookedAt.toLocal())};
  var d = _day(now);
  if (!days.contains(d)) d = DateTime(d.year, d.month, d.day - 1);
  var streak = 0;
  while (days.contains(d)) {
    streak++;
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return streak;
}
