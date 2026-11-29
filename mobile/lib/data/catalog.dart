import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/dish.dart';
import '../services/api_client.dart';
import 'categories.dart';
import 'mock_data.dart';

/// Everything the app needs to suggest and show dishes.
///
/// Starts with the built-in offline copy, then swaps in the backend's data
/// as soon as the API answers. If the API is down, the app keeps working.
class Catalog {
  const Catalog({
    required this.dishes,
    required this.chips,
    required this.emoji,
    required this.staples,
    required this.synonyms,
    required this.fromServer,
    this.groups = kIngredientGroups,
  });

  final List<Dish> dishes;

  /// Ingredients shown as chips, in display order.
  final List<String> chips;
  final Map<String, String> emoji;
  final Set<String> staples;

  /// Spoken word -> ingredient name (دجاج -> فراخ).
  final Map<String, String> synonyms;
  final bool fromServer;

  /// Ingredient -> Home screen group (from the backend, else the built-in list).
  final Map<String, IngredientCategory> groups;

  IngredientCategory? groupOf(String ingredient) =>
      groups[ingredient] ?? kIngredientGroups[ingredient];

  static const offline = Catalog(
    dishes: kDishes,
    chips: kAllIngredients,
    emoji: kIngredientEmoji,
    staples: kStaples,
    synonyms: kSynonyms,
    fromServer: false,
  );

  Dish? dishById(String id) {
    for (final d in dishes) {
      if (d.id == id) return d;
    }
    return null;
  }

  factory Catalog.fromApi(List<IngredientInfo> ingredients, List<Dish> dishes) {
    final synonyms = <String, String>{};
    for (final i in ingredients) {
      synonyms[i.name] = i.name;
      for (final a in i.aliases) {
        synonyms[a] = i.name;
      }
    }
    return Catalog(
      dishes: dishes,
      chips: [
        for (final i in ingredients)
          if (i.selectable) i.name
      ],
      emoji: {
        for (final i in ingredients)
          if (i.emoji != null) i.name: i.emoji!
      },
      staples: {
        for (final i in ingredients)
          if (i.staple) i.name
      },
      synonyms: synonyms,
      fromServer: true,
      groups: {
        for (final i in ingredients)
          if (categoryFromCode(i.category) != null) i.name: categoryFromCode(i.category)!
      },
    );
  }
}

class CatalogNotifier extends Notifier<Catalog> {
  @override
  Catalog build() {
    Future.microtask(refresh);
    return Catalog.offline;
  }

  Future<void> refresh() async {
    try {
      final api = ref.read(apiClientProvider);
      final ingredients = await api.fetchIngredients();
      final dishes = await api.fetchDishes();
      if (dishes.isEmpty || ingredients.isEmpty) return;
      state = Catalog.fromApi(ingredients, dishes);
      debugPrint('Catalog: loaded ${dishes.length} dishes from $kApiBaseUrl');
    } catch (e) {
      debugPrint('Catalog: backend not reachable, using offline data ($e)');
    }
  }
}

final catalogProvider =
    NotifierProvider<CatalogNotifier, Catalog>(CatalogNotifier.new);
