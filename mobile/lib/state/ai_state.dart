import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog.dart';
import '../data/categories.dart';
import '../models/dish.dart';
import '../services/api_client.dart';
import 'kitchen_state.dart';

enum AiStatus { idle, loading, done, error }

/// A suggested dish plus an optional tag ("مجرَّبة" / "محفوظة").
class AiResult {
  const AiResult(this.match, this.tag);

  final DishMatch match;
  final String? tag;
}

class AiState {
  const AiState({
    this.status = AiStatus.idle,
    this.results = const [],
    this.pending = 0,
    this.error,
    this.requestKey,
  });

  /// `loading` can already have [results]: the fastest providers answered,
  /// the others are still working.
  final AiStatus status;
  final List<AiResult> results;

  /// AI services still working (the user never sees which ones).
  final int pending;
  final String? error;

  /// Which ingredients/meal/mood the results belong to.
  final String? requestKey;
}

/// Holds the last "اقتراحات ذكية" answer so the recipe and cook screens
/// can open AI dishes (they are not part of the catalog).
class AiNotifier extends Notifier<AiState> {
  static const _pollEvery = Duration(milliseconds: 1200);
  static const _giveUpAfter = Duration(seconds: 330);

  /// Bumped on every new request so an old polling loop stops by itself.
  int _generation = 0;

  @override
  AiState build() {
    ref.onDispose(() => _generation++);
    return const AiState();
  }

  static String keyFor(KitchenState k) {
    final ingredients = k.selected.toList()..sort();
    return '${ingredients.join(',')}|${k.meal.name}|${k.mood.name}';
  }

  /// Asks every free AI provider at once and shows each answer as it arrives.
  /// Reuses the last answer when nothing changed (unless [force]).
  Future<void> fetch({bool force = false}) async {
    final kitchen = ref.read(kitchenProvider);
    final key = keyFor(kitchen);
    if (!force && state.requestKey == key && state.status == AiStatus.done) return;
    if (!force && state.requestKey == key && state.status == AiStatus.loading) return;

    final gen = ++_generation;
    state = AiState(status: AiStatus.loading, requestKey: key);
    final api = ref.read(apiClientProvider);
    final started = DateTime.now();

    try {
      var snap = await api.startAiJob(
        ingredients: kitchen.selected,
        mood: kitchen.mood,
        meal: kitchen.meal,
        fresh: force,
      );
      while (true) {
        if (gen != _generation) return; // a newer request took over
        _apply(snap, key);
        if (snap.done) return;
        if (DateTime.now().difference(started) > _giveUpAfter) {
          _stopWaiting(key, timedOut: true);
          return;
        }
        await Future<void>.delayed(_pollEvery);
        if (gen != _generation) return;
        snap = await api.fetchAiJob(snap.id);
      }
    } catch (e) {
      if (gen != _generation) return;
      if (state.results.isNotEmpty) {
        _stopWaiting(key); // keep what we already have
      } else {
        state = AiState(status: AiStatus.error, requestKey: key, error: e.toString());
      }
    }
  }

  void _apply(AiJobSnapshot snap, String key) {
    final kitchen = ref.read(kitchenProvider);
    final catalog = ref.read(catalogProvider);
    bool isSpice(String name) => catalog.groupOf(name) == IngredientCategory.spices;
    int score(AiResult r) =>
        coverageOf(r.match.dish, kitchen.selected, catalog.staples, isSpice).score;

    // Services answer at different times; keep the dish that uses most of what
    // the user picked on top (stable: ties keep the order they arrived in).
    final arrived = [
      for (final item in snap.results)
        AiResult(DishMatch(item.suggestion.dish, item.suggestion.missing), item.tag),
    ];
    final indexed = [for (var i = 0; i < arrived.length; i++) (i: i, r: arrived[i], s: score(arrived[i]))]
      ..sort((a, b) => b.s != a.s ? b.s.compareTo(a.s) : a.i.compareTo(b.i));
    final results = [for (final e in indexed) e.r];
    if (snap.done && results.isEmpty) {
      state = AiState(
        status: AiStatus.error,
        requestKey: key,
        error: snap.error ?? 'المساعد مالقاش اقتراحات مناسبة، جرّب تزوّد مكونات',
      );
      return;
    }
    state = AiState(
      status: snap.done ? AiStatus.done : AiStatus.loading,
      requestKey: key,
      results: results,
      pending: snap.pending,
    );
  }

  /// Stops waiting for slow providers: keeps the dishes we have, or shows an error.
  void _stopWaiting(String key, {bool timedOut = false}) {
    if (state.results.isEmpty) {
      state = AiState(
        status: AiStatus.error,
        requestKey: key,
        error: timedOut ? 'المساعد اتأخر قوي، جرّب تاني بعد شوية' : 'حصلت مشكلة',
      );
      return;
    }
    state = AiState(
      status: AiStatus.done,
      requestKey: key,
      results: state.results,
    );
  }
}

final aiProvider = NotifierProvider<AiNotifier, AiState>(AiNotifier.new);

bool isAiDish(String id) => id.startsWith('ai-');

/// Finds a dish in the catalog, or among the last AI suggestions.
Dish? findDish(WidgetRef ref, String id) {
  final fromCatalog = ref.read(catalogProvider).dishById(id);
  if (fromCatalog != null) return fromCatalog;
  for (final r in ref.read(aiProvider).results) {
    if (r.match.dish.id == id) return r.match.dish;
  }
  return null;
}
