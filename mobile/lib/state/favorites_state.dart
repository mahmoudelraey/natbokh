import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dish.dart';

/// "المفضلة": dishes the user hearted, newest first. Kept on the phone with a
/// full copy of each recipe, so AI dishes still open later and no login is needed.
class FavoritesNotifier extends Notifier<List<Dish>> {
  static const _key = 'favorite_dishes';

  @override
  List<Dish> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final dishes = <Dish>[];
    for (final raw in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        dishes.add(Dish.fromJson(jsonDecode(raw) as Map<String, dynamic>));
      } catch (_) {}
    }
    // Keep anything hearted while loading.
    state = [...state, for (final d in dishes) if (!state.any((s) => s.id == d.id)) d];
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [for (final d in state) jsonEncode(d.toJson())]);
  }

  bool contains(String id) => state.any((d) => d.id == id);

  /// Returns true when the dish is now a favorite.
  bool toggle(Dish dish) {
    final added = !contains(dish.id);
    state = added ? [dish, ...state] : [for (final d in state) if (d.id != dish.id) d];
    _save();
    return added;
  }

  void remove(String id) {
    state = [for (final d in state) if (d.id != id) d];
    _save();
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<Dish>>(FavoritesNotifier.new);
