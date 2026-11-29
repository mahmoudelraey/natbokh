import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog.dart';
import '../models/dish.dart';

class KitchenState {
  const KitchenState({
    required this.selected,
    required this.mode,
    required this.mood,
    required this.meal,
  });

  /// Ingredients the user has.
  final Set<String> selected;
  final InputMode mode;
  final Mood mood;
  final Meal meal;

  KitchenState copyWith({
    Set<String>? selected,
    InputMode? mode,
    Mood? mood,
    Meal? meal,
  }) {
    return KitchenState(
      selected: selected ?? this.selected,
      mode: mode ?? this.mode,
      mood: mood ?? this.mood,
      meal: meal ?? this.meal,
    );
  }
}

class KitchenNotifier extends Notifier<KitchenState> {
  @override
  KitchenState build() => KitchenState(
        // Nothing picked at start: the user chooses what they have.
        selected: const <String>{},
        mode: InputMode.pick,
        mood: Mood.fast,
        meal: MealLabel.forNow(),
      );

  void toggle(String ingredient) {
    final next = {...state.selected};
    if (!next.remove(ingredient)) next.add(ingredient);
    state = state.copyWith(selected: next);
  }

  void addAll(Iterable<String> ingredients) {
    state = state.copyWith(selected: {...state.selected, ...ingredients});
  }

  void setMode(InputMode mode) => state = state.copyWith(mode: mode);

  void setMood(Mood mood) => state = state.copyWith(mood: mood);

  void setMeal(Meal meal) => state = state.copyWith(meal: meal);
}

final kitchenProvider =
    NotifierProvider<KitchenNotifier, KitchenState>(KitchenNotifier.new);

/// A dish plus what the user is missing for it.
class DishMatch {
  const DishMatch(this.dish, this.missing, {this.assumed = const []});

  final Dish dish;
  final List<String> missing;

  /// Basics (زيت، ملح، مية) the dish uses that the user didn't select.
  /// We assume most homes have them, so they don't lower the match or hide
  /// the dish, but the recipe asks the user to check.
  final List<String> assumed;

  bool get isComplete => missing.isEmpty;

  int get percent {
    final total = dish.ingredients.length;
    if (total == 0) return 100;
    return ((total - missing.length) * 100 / total).round();
  }
}

DishMatch matchDish(Dish dish, Set<String> have, Set<String> staples) {
  return DishMatch(
    dish,
    [
      for (final i in dish.ingredients)
        if (!have.contains(i.name) && !staples.contains(i.name)) i.name,
    ],
    assumed: [
      for (final i in dish.ingredients)
        if (!have.contains(i.name) && staples.contains(i.name)) i.name,
    ],
  );
}

/// Same rules as the backend's SuggestionRanker:
/// dishes for the chosen meal, missing at most 2 ingredients,
/// the chosen mood first, then fewest missing, then fastest.
final suggestionsProvider = Provider<List<DishMatch>>((ref) {
  final kitchen = ref.watch(kitchenProvider);
  final catalog = ref.watch(catalogProvider);

  final matches = catalog.dishes
      .where((d) => d.meals.contains(kitchen.meal))
      .map((d) => matchDish(d, kitchen.selected, catalog.staples))
      .where((m) => m.missing.length <= 2)
      .toList();

  int compare(DishMatch a, DishMatch b) {
    final byMissing = a.missing.length.compareTo(b.missing.length);
    return byMissing != 0 ? byMissing : a.dish.minutes.compareTo(b.dish.minutes);
  }

  final preferred = matches
      .where((m) => m.dish.moods.contains(kitchen.mood))
      .toList()
    ..sort(compare);
  final rest = matches
      .where((m) => !m.dish.moods.contains(kitchen.mood))
      .toList()
    ..sort(compare);

  return [...preferred, ...rest];
});
