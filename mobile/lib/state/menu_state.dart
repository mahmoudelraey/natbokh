import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dish.dart';

/// "منيو النهارده": several dishes cooked for the same meal, e.g.
/// شوربة لسان عصفور + محشي ورق عنب + لحمة مسلوقة. Kept on the phone and
/// started fresh every day. Cooking goes dish after dish.
class MenuState {
  const MenuState({this.dishes = const [], this.cooked = const {}, this.courses = const {}});

  /// In cooking order.
  final List<Dish> dishes;

  /// Ids of dishes already cooked today.
  final Set<String> cooked;

  /// Optional course per dish id ("شوربة"، "طبق رئيسي"…) from full-meal suggestions.
  final Map<String, String> courses;

  bool contains(String id) => dishes.any((d) => d.id == id);

  /// Next dish to cook, or null when everything is cooked.
  Dish? get next {
    for (final d in dishes) {
      if (!cooked.contains(d.id)) return d;
    }
    return null;
  }

  int get totalMinutes => dishes.fold(0, (sum, d) => sum + d.minutes);
}

class MenuNotifier extends Notifier<MenuState> {
  static const _dishesKey = 'menu_dishes';
  static const _cookedKey = 'menu_cooked';
  static const _coursesKey = 'menu_courses';
  static const _dayKey = 'menu_day';

  @override
  MenuState build() {
    _load();
    return const MenuState();
  }

  static String _today() {
    final n = DateTime.now();
    return '${n.year}-${n.month}-${n.day}';
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_dayKey) != _today()) {
      await _clearSaved(prefs); // a new day, a new menu
      return;
    }
    final dishes = <Dish>[];
    for (final raw in prefs.getStringList(_dishesKey) ?? const <String>[]) {
      try {
        dishes.add(Dish.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    Map<String, String> courses = {};
    try {
      courses = (jsonDecode(prefs.getString(_coursesKey) ?? '{}') as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {}
    if (state.dishes.isEmpty) {
      state = MenuState(
        dishes: dishes,
        cooked: (prefs.getStringList(_cookedKey) ?? const []).toSet(),
        courses: courses,
      );
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_dayKey, _today());
    await prefs.setStringList(_dishesKey, [for (final d in state.dishes) jsonEncode(d.toJson())]);
    await prefs.setStringList(_cookedKey, state.cooked.toList());
    await prefs.setString(_coursesKey, jsonEncode(state.courses));
  }

  Future<void> _clearSaved(SharedPreferences prefs) async {
    await prefs.remove(_dishesKey);
    await prefs.remove(_cookedKey);
    await prefs.remove(_coursesKey);
    await prefs.setString(_dayKey, _today());
  }

  void add(Dish dish, {String? course}) {
    if (state.contains(dish.id)) return;
    state = MenuState(
      dishes: [...state.dishes, dish],
      cooked: state.cooked,
      courses: {...state.courses, if (course != null && course.isNotEmpty) dish.id: course},
    );
    _save();
  }

  /// A whole suggested meal in one tap; returns how many dishes were new.
  int addAll(Iterable<(Dish, String?)> dishes) {
    var added = 0;
    for (final (dish, course) in dishes) {
      if (!state.contains(dish.id)) {
        add(dish, course: course);
        added++;
      }
    }
    return added;
  }

  void remove(String id) {
    state = MenuState(
      dishes: [for (final d in state.dishes) if (d.id != id) d],
      cooked: {...state.cooked}..remove(id),
      courses: {...state.courses}..remove(id),
    );
    _save();
  }

  void toggle(Dish dish) => state.contains(dish.id) ? remove(dish.id) : add(dish);

  /// Moves a dish one place up (-1) or down (+1) in the cooking order.
  void move(String id, int delta) {
    final list = [...state.dishes];
    final i = list.indexWhere((d) => d.id == id);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= list.length) return;
    final d = list.removeAt(i);
    list.insert(j, d);
    state = MenuState(dishes: list, cooked: state.cooked, courses: state.courses);
    _save();
  }

  void markCooked(String id) {
    if (!state.contains(id) || state.cooked.contains(id)) return;
    state = MenuState(dishes: state.dishes, cooked: {...state.cooked, id}, courses: state.courses);
    _save();
  }

  Future<void> clear() async {
    state = const MenuState();
    await _clearSaved(await SharedPreferences.getInstance());
  }
}

final menuProvider = NotifierProvider<MenuNotifier, MenuState>(MenuNotifier.new);

/// One ingredient for the whole menu: quantities of the same unit are added up.
class MenuIngredient {
  const MenuIngredient(this.name, this.amounts, this.dishes);

  final String name;

  /// e.g. ["٢ كوب", "١ كيلو"] when the dishes use different units.
  final List<(double, String)> amounts;

  /// Names of the dishes that use it.
  final List<String> dishes;
}

/// All ingredients of the menu, in the order they first appear.
List<MenuIngredient> combineIngredients(List<Dish> dishes) {
  final order = <String>[];
  final qty = <String, Map<String, double>>{};
  final usedBy = <String, List<String>>{};
  for (final dish in dishes) {
    for (final i in dish.ingredients) {
      if (!qty.containsKey(i.name)) {
        order.add(i.name);
        qty[i.name] = {};
        usedBy[i.name] = [];
      }
      qty[i.name]!.update(i.unit, (v) => v + i.qty, ifAbsent: () => i.qty);
      if (!usedBy[i.name]!.contains(dish.name)) usedBy[i.name]!.add(dish.name);
    }
  }
  return [
    for (final name in order)
      MenuIngredient(name, [for (final e in qty[name]!.entries) (e.value, e.key)], usedBy[name]!),
  ];
}
