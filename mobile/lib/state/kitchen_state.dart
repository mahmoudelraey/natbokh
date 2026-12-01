import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog.dart';
import '../data/categories.dart';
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
        // Breakfast is selected when the app opens; the user can switch.
        meal: Meal.breakfast,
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

/// How many of the user's picked ingredients a dish uses.
/// Main ingredients count double, spices once (same as the backend).
class Coverage {
  const Coverage(this.main, this.minor);

  final int main;
  final int minor;

  int get score => main * 2 + minor;
}

Coverage coverageOf(
  Dish dish,
  Set<String> have,
  Set<String> staples,
  bool Function(String name) isSpice,
) {
  var main = 0;
  var minor = 0;
  for (final name in {for (final i in dish.ingredients) i.name}) {
    if (!have.contains(name) || staples.contains(name)) continue;
    if (isSpice(name)) {
      minor++;
    } else {
      main++;
    }
  }
  return Coverage(main, minor);
}

/// Main ingredients a dish must use: [minMain], capped at how many the user picked.
int requiredMain(
  Set<String> have,
  Set<String> staples,
  bool Function(String name) isSpice,
  int minMain,
) {
  final picked = have.where((i) => !staples.contains(i) && !isSpice(i)).length;
  return picked < minMain ? picked : minMain;
}

bool isRelevant(Coverage c, int required) => c.score > 0 && c.main >= required;

/// Same rules as the backend's SuggestionRanker:
/// dishes for the chosen meal that use what the user picked, missing at most
/// 2 ingredients; the chosen mood first, then the dish using most of the picked
/// ingredients (مكرونة + عدس + طماطم → كشري first), then fewest missing, then fastest.
final suggestionsProvider = Provider<List<DishMatch>>((ref) {
  final kitchen = ref.watch(kitchenProvider);
  final catalog = ref.watch(catalogProvider);
  bool isSpice(String name) => catalog.groupOf(name) == IngredientCategory.spices;
  final required = requiredMain(kitchen.selected, catalog.staples, isSpice, 1);

  final scored = <({DishMatch match, Coverage cov})>[
    for (final d in catalog.dishes)
      if (d.meals.contains(kitchen.meal))
        (
          match: matchDish(d, kitchen.selected, catalog.staples),
          cov: coverageOf(d, kitchen.selected, catalog.staples, isSpice),
        ),
  ].where((s) => s.match.missing.length <= 2 && isRelevant(s.cov, required)).toList();

  int compare(({DishMatch match, Coverage cov}) a, ({DishMatch match, Coverage cov}) b) {
    final aMood = a.match.dish.moods.contains(kitchen.mood);
    final bMood = b.match.dish.moods.contains(kitchen.mood);
    if (aMood != bMood) return aMood ? -1 : 1;
    final byCoverage = b.cov.score.compareTo(a.cov.score);
    if (byCoverage != 0) return byCoverage;
    final byMissing = a.match.missing.length.compareTo(b.match.missing.length);
    if (byMissing != 0) return byMissing;
    return a.match.dish.minutes.compareTo(b.match.dish.minutes);
  }

  scored.sort(compare);
  return [for (final s in scored) s.match];
});
