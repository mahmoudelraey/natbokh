import '../models/dish.dart';
import '../utils/arabic.dart';
import 'catalog.dart';

/// Dishes for a search, best first:
/// 1. the name (or another name: فلافل = طعمية) starts with it, 2. a name has it,
/// 3. a name has it with a small typo, 4. cooked with that ingredient (or another name for it: دجاج = فراخ), the
/// more central the ingredient (earlier in the recipe), the earlier.
/// Basics everyone has (ملح، زيت…) don't count as ingredients here.
List<Dish> searchDishes(Iterable<Dish> dishes, String query, Catalog catalog) {
  final q = normalizeAr(query);
  if (q.isEmpty) return dishes.toList();
  final viaSynonym = {
    for (final e in catalog.synonyms.entries)
      if (arMatches(e.key, query)) e.value
  };
  bool usesIt(String ingredient) =>
      !catalog.staples.contains(ingredient) && (arMatches(ingredient, query) || viaSynonym.contains(ingredient));

  final scored = <(Dish, int)>[];
  for (final d in dishes) {
    final names = [d.name, ...d.aliases];
    final normalized = [for (final n in names) normalizeAr(n)];
    int? score;
    if (normalized.any((n) => n.startsWith(q))) {
      score = 0;
    } else if (normalized.any((n) => n.contains(q))) {
      score = 1;
    } else if (names.any((n) => arMatches(n, query))) {
      score = 2;
    } else {
      final at = d.ingredients.indexWhere((i) => usesIt(i.name));
      if (at >= 0) score = 3 + (at > 20 ? 20 : at);
    }
    if (score != null) scored.add((d, score));
  }
  scored.sort((a, b) => a.$2 != b.$2 ? a.$2 - b.$2 : a.$1.name.length - b.$1.name.length);
  return [for (final e in scored) e.$1];
}
