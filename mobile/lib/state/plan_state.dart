import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dish.dart';

/// How many days "خطة الأسبوع" shows: today and the 6 days after it.
const kPlanDays = 7;

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

String _key(DateTime day) => '${day.year}-${day.month}-${day.day}';

DateTime? _parse(String s) {
  final p = s.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  return y == null || m == null || d == null ? null : DateTime(y, m, d);
}

/// The days of the plan, from today.
List<DateTime> planDays([DateTime? now]) {
  final today = _day(now ?? DateTime.now());
  return [for (var i = 0; i < kPlanDays; i++) DateTime(today.year, today.month, today.day + i)];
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

/// "النهارده"، "بكرة"، or the weekday name.
String planDayLabel(DateTime day, [DateTime? now]) {
  final today = _day(now ?? DateTime.now());
  final d = _day(day);
  if (d == today) return 'النهارده';
  if (d == DateTime(today.year, today.month, today.day + 1)) return 'بكرة';
  return _weekdays[d.weekday]!;
}

/// One dish planned for one meal of one day.
class PlanEntry {
  const PlanEntry({required this.day, required this.meal, required this.dish});

  /// Midnight, local time.
  final DateTime day;
  final Meal meal;
  final Dish dish;

  Map<String, dynamic> toJson() => {'day': _key(day), 'meal': meal.name, 'dish': dish.toJson()};

  static PlanEntry? fromJson(Map<String, dynamic> j) {
    final day = _parse(j['day'] as String? ?? '');
    final meal = Meal.values.where((m) => m.name == j['meal']).firstOrNull;
    final dish = j['dish'];
    if (day == null || meal == null || dish is! Map<String, dynamic>) return null;
    return PlanEntry(day: day, meal: meal, dish: Dish.fromJson(dish));
  }
}

/// "خطة الأسبوع": what to cook for the next 7 days, and one shopping list for all of it.
class WeekPlan {
  const WeekPlan({this.entries = const [], this.bought = const {}});

  final List<PlanEntry> entries;

  /// Ingredient names ticked in the shopping list.
  final Set<String> bought;

  List<PlanEntry> on(DateTime day, [Meal? meal]) => [
        for (final e in entries)
          if (e.day == _day(day) && (meal == null || e.meal == meal)) e,
      ];

  bool has(DateTime day, Meal meal, String dishId) =>
      entries.any((e) => e.day == _day(day) && e.meal == meal && e.dish.id == dishId);

  /// Every planned dish (a dish planned twice counts twice: twice the ingredients).
  List<Dish> get dishes => [for (final e in entries) e.dish];

  /// Days the dish is planned on, for "في الخطة" on the recipe page.
  int timesPlanned(String dishId) => entries.where((e) => e.dish.id == dishId).length;
}

class PlanNotifier extends Notifier<WeekPlan> {
  static const _entriesKey = 'plan_entries';
  static const _boughtKey = 'plan_bought';

  @override
  WeekPlan build() {
    _load();
    return const WeekPlan();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final today = _day(DateTime.now());
    final entries = <PlanEntry>[];
    for (final raw in prefs.getStringList(_entriesKey) ?? const <String>[]) {
      try {
        final e = PlanEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        if (e != null && !e.day.isBefore(today)) entries.add(e); // past days drop off
      } catch (_) {}
    }
    if (state.entries.isEmpty) {
      state = WeekPlan(entries: _sorted(entries), bought: (prefs.getStringList(_boughtKey) ?? const []).toSet());
      if (entries.isEmpty) await prefs.remove(_boughtKey);
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_entriesKey, [for (final e in state.entries) jsonEncode(e.toJson())]);
    await prefs.setStringList(_boughtKey, state.bought.toList());
  }

  static List<PlanEntry> _sorted(List<PlanEntry> list) => [...list]
    ..sort((a, b) {
      final d = a.day.compareTo(b.day);
      return d != 0 ? d : a.meal.index - b.meal.index;
    });

  /// False when the dish is already on that meal.
  bool add(DateTime day, Meal meal, Dish dish) {
    if (state.has(day, meal, dish.id)) return false;
    state = WeekPlan(
      entries: _sorted([...state.entries, PlanEntry(day: _day(day), meal: meal, dish: dish)]),
      bought: state.bought,
    );
    _save();
    return true;
  }

  void remove(PlanEntry entry) {
    state = WeekPlan(
      entries: [for (final e in state.entries) if (!identical(e, entry)) e],
      bought: state.bought,
    );
    _save();
  }

  void toggleBought(String ingredient) {
    final bought = {...state.bought};
    if (!bought.remove(ingredient)) bought.add(ingredient);
    state = WeekPlan(entries: state.entries, bought: bought);
    _save();
  }

  Future<void> clear() async {
    state = const WeekPlan();
    await _save();
  }
}

final planProvider = NotifierProvider<PlanNotifier, WeekPlan>(PlanNotifier.new);
