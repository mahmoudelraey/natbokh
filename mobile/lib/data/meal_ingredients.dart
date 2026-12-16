import '../models/dish.dart';
import 'catalog.dart';
import 'categories.dart';

/// What Home offers first under "اختار مكوناتك" for appetizers and sweets, instead of
/// the general groups. Other meals have none.
class MealIngredients {
  const MealIngredients({required this.title, required this.subtitle, required this.featured, required this.groups});

  final String title;
  final String subtitle;

  /// Shown as photo tiles, in this order (only the ones the catalog knows).
  final List<String> featured;

  /// Ingredient groups that suit this kind of dish.
  final List<IngredientCategory> groups;

  static const _appetizer = MealIngredients(
    title: 'مكونات مناسبة للمقبلات',
    subtitle: 'لشوربة وسلطات ومخللات على ذوقك',
    featured: [
      'خيار', 'طماطم', 'حمص', 'طحينة', 'زبادي', 'باذنجان', 'ليمون', 'بنجر', 'زيتون أخضر', 'عدس', 'بقدونس', 'بطاطس',
    ],
    groups: [IngredientCategory.vegetables, IngredientCategory.legumes, IngredientCategory.dairy],
  );

  static const _dessert = MealIngredients(
    title: 'مكونات مناسبة للحلويات',
    subtitle: 'لحلويات لذيذة ومتوازنة',
    featured: [
      'فانيليا', 'موز', 'عسل', 'مكسرات', 'شوكولاتة', 'فراولة', 'قشطة', 'جوز هند', 'كاكاو', 'برتقال', 'تفاح', 'زبيب',
    ],
    groups: [IngredientCategory.starches, IngredientCategory.protein, IngredientCategory.dairy],
  );

  static MealIngredients? of(Meal meal) => switch (meal) {
        Meal.appetizer => _appetizer,
        Meal.dessert => _dessert,
        _ => null,
      };
}

/// Ingredients the dishes of [meal] use, most used first (no staples).
List<String> ingredientsOf(Catalog catalog, Meal meal) {
  final uses = <String, int>{};
  for (final d in catalog.dishes) {
    if (!d.meals.contains(meal)) continue;
    for (final name in {for (final i in d.ingredients) i.name}) {
      if (!catalog.staples.contains(name)) uses[name] = (uses[name] ?? 0) + 1;
    }
  }
  return uses.keys.toList()..sort((a, b) => uses[b]! - uses[a]!);
}
