import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/catalog.dart';
import '../data/categories.dart';
import '../models/dish.dart';
import '../services/api_client.dart';
import '../utils/arabic.dart';
import 'favorites_state.dart';
import 'history_state.dart';
import 'kitchen_state.dart';
import 'menu_state.dart';
import 'trending_state.dart';

enum AiStatus { idle, loading, done, error }

/// A suggested dish plus an optional tag ("مجرَّبة" / "محفوظة").
class AiResult {
  const AiResult(this.match, this.tag, {this.meal, this.course});

  final DishMatch match;
  final String? tag;

  /// Full meals: dishes with the same number are one meal; [course] = شوربة، طبق رئيسي…
  final int? meal;
  final String? course;
}

AiResult _resultOf(AiJobItem item) => AiResult(
      DishMatch(item.suggestion.dish, item.suggestion.missing),
      item.tag,
      meal: item.meal,
      course: item.course,
    );

class AiState {
  const AiState({
    this.status = AiStatus.idle,
    this.results = const [],
    this.pending = 0,
    this.error,
    this.requestKey,
    this.open = false,
    this.remaining,
    this.limitReached = false,
    this.loadingMore = false,
    this.moreMessage,
    this.combo = false,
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

  /// "اقترح عليّا على طول": asked without ingredients, so every ingredient is
  /// something to buy, not something "missing".
  final bool open;

  /// AI requests this phone has left today (null when the server doesn't say).
  final int? remaining;

  /// Today's AI requests are used up: no more "اقتراحات أكتر" until tomorrow.
  final bool limitReached;

  /// "اقتراحات أكتر" is working: new dishes are added under the current ones.
  final bool loadingMore;

  /// Why "اقتراحات أكتر" found nothing new (shown under the list).
  final String? moreMessage;

  /// "اقترح منيو كامل": results are full meals (grouped by [AiResult.meal]).
  final bool combo;

  AiState copyWith({
    AiStatus? status,
    List<AiResult>? results,
    int? pending,
    int? remaining,
    bool? limitReached,
    bool? loadingMore,
    String? moreMessage,
    bool clearMoreMessage = false,
  }) =>
      AiState(
        status: status ?? this.status,
        results: results ?? this.results,
        pending: pending ?? this.pending,
        error: error,
        requestKey: requestKey,
        open: open,
        remaining: remaining ?? this.remaining,
        limitReached: limitReached ?? this.limitReached,
        loadingMore: loadingMore ?? this.loadingMore,
        moreMessage: clearMoreMessage ? null : moreMessage ?? this.moreMessage,
        combo: combo,
      );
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

  static String keyFor(KitchenState k, {bool open = false, bool combo = false}) {
    if (combo) return 'combo|${(k.selected.toList()..sort()).join(',')}|${k.meal.name}|${k.mood.name}';
    if (open) return 'open|${k.meal.name}|${k.mood.name}';
    final ingredients = k.selected.toList()..sort();
    return '${ingredients.join(',')}|${k.meal.name}|${k.mood.name}';
  }

  /// Asks every free AI provider at once and shows each answer as it arrives.
  /// Reuses the last answer when nothing changed (unless [force]).
  /// [open]: ignore the picked ingredients and let the AI choose for the meal and mood.
  /// [combo]: full meals of 2–3 dishes ("اقترح منيو كامل"); picked ingredients are a hint.
  Future<void> fetch({bool force = false, bool open = false, bool combo = false}) async {
    final kitchen = ref.read(kitchenProvider);
    final key = keyFor(kitchen, open: open, combo: combo);
    if (!force && state.requestKey == key && state.status == AiStatus.done) return;
    if (!force && state.requestKey == key && state.status == AiStatus.loading) return;

    final gen = ++_generation;
    state = AiState(
        status: AiStatus.loading,
        requestKey: key,
        open: open,
        combo: combo,
        remaining: state.remaining,
        limitReached: state.limitReached);
    final api = ref.read(apiClientProvider);
    await _follow(gen, key, open, combo, () => api.startAiJob(
          ingredients: open ? const <String>{} : kitchen.selected,
          mood: kitchen.mood,
          meal: kitchen.meal,
          fresh: force,
          combo: combo,
        ));
  }

  /// A recipe for one dish by name ("اسأل الذكاء الاصطناعي عن «كشك»"): ours when we
  /// have it, else one AI service writes it.
  Future<void> fetchNamed(String name, {bool force = false}) async {
    final meal = ref.read(kitchenProvider).meal;
    final key = 'named|${normalizeAr(name)}';
    if (!force && state.requestKey == key && state.status != AiStatus.error && state.status != AiStatus.idle) return;
    final gen = ++_generation;
    // "open": every ingredient is something to buy, not "missing".
    state = AiState(
        status: AiStatus.loading,
        requestKey: key,
        open: true,
        remaining: state.remaining,
        limitReached: state.limitReached);
    final api = ref.read(apiClientProvider);
    await _follow(gen, key, true, false, () => api.startNamedAiJob(name: name, meal: meal));
  }

  /// Starts a job with [start], then shows each answer as it arrives until it's done.
  Future<void> _follow(int gen, String key, bool open, bool combo, Future<AiJobSnapshot> Function() start) async {
    final api = ref.read(apiClientProvider);
    final started = DateTime.now();
    try {
      var snap = await start();
      while (true) {
        if (gen != _generation) return; // a newer request took over
        _apply(snap, key, open, combo);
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
        state = AiState(
          status: AiStatus.error,
          requestKey: key,
          error: e.toString(),
          open: open,
          combo: combo,
          remaining: e is AiLimitException ? 0 : state.remaining,
          limitReached: e is AiLimitException || state.limitReached,
        );
      }
    }
  }

  /// "اقتراحات أكتر": asks the AI for different dishes and adds them under the
  /// ones already shown (nothing on screen is replaced).
  Future<void> loadMore() async {
    if (state.loadingMore || state.status != AiStatus.done || state.limitReached) return;
    final key = state.requestKey;
    if (key == null) return;
    final kitchen = ref.read(kitchenProvider);
    final open = state.open;
    final combo = state.combo;
    final gen = _generation; // a new main request cancels this one
    final shown = [for (final r in state.results) r.match.dish.name];
    final before = state.results.length;
    state = state.copyWith(loadingMore: true, clearMoreMessage: true);
    final api = ref.read(apiClientProvider);
    final started = DateTime.now();

    try {
      var snap = await api.startAiJob(
        ingredients: open ? const <String>{} : kitchen.selected,
        mood: kitchen.mood,
        meal: kitchen.meal,
        fresh: true,
        exclude: shown,
        combo: combo,
      );
      while (true) {
        if (gen != _generation || state.requestKey != key) return;
        _appendMore(snap);
        if (snap.done || DateTime.now().difference(started) > _giveUpAfter) break;
        await Future<void>.delayed(_pollEvery);
        if (gen != _generation || state.requestKey != key) return;
        snap = await api.fetchAiJob(snap.id);
      }
      state = state.copyWith(
        loadingMore: false,
        moreMessage: state.results.length == before
            ? (snap.limitReached
                ? 'خلصت اقتراحات الذكاء الاصطناعي بتاعة النهارده، ارجع بكرة ✨'
                : 'مالقيناش أكلات جديدة دلوقتي، جرّب كمان شوية')
            : null,
      );
    } catch (e) {
      if (gen != _generation || state.requestKey != key) return;
      state = state.copyWith(
        loadingMore: false,
        moreMessage: e.toString(),
        limitReached: e is AiLimitException ? true : null,
        remaining: e is AiLimitException ? 0 : null,
      );
    }
  }

  /// Adds new dishes from a "اقتراحات أكتر" answer (skips any already shown).
  void _appendMore(AiJobSnapshot snap) {
    // Full meals: the same dish (e.g. rice) may be in two menus.
    final seen = {for (final r in state.results) (r.meal, normalizeAr(r.match.dish.name))};
    final added = <AiResult>[];
    for (final item in snap.results) {
      final result = _resultOf(item);
      if (seen.add((result.meal, normalizeAr(result.match.dish.name)))) added.add(result);
    }
    state = state.copyWith(
      results: added.isEmpty ? null : [...state.results, ...added],
      remaining: snap.remaining,
      limitReached: snap.limitReached ? true : null,
    );
  }

  void _apply(AiJobSnapshot snap, String key, bool open, bool combo) {
    final kitchen = ref.read(kitchenProvider);
    final catalog = ref.read(catalogProvider);
    bool isSpice(String name) => catalog.groupOf(name) == IngredientCategory.spices;
    // Open mode: nothing was picked, so keep the AI's own order (best for the meal and mood).
    // Full meals: keep the AI's order too, so each meal's dishes stay together.
    int score(AiResult r) => open || combo
        ? 0
        : coverageOf(r.match.dish, kitchen.selected, catalog.staples, isSpice).score;

    // Services answer at different times; keep the dish that uses most of what
    // the user picked on top (stable: ties keep the order they arrived in).
    final arrived = [for (final item in snap.results) _resultOf(item)];
    // Our own and saved recipes (shown first, right away) stay on top: AI dishes join
    // under them, so the list doesn't jump while it's being read.
    int ours(AiResult r) => r.tag == null ? 1 : 0;
    final indexed = [for (var i = 0; i < arrived.length; i++) (i: i, r: arrived[i], s: score(arrived[i]))]
      ..sort((a, b) => ours(a.r) != ours(b.r)
          ? ours(a.r) - ours(b.r)
          : b.s != a.s
              ? b.s.compareTo(a.s)
              : a.i.compareTo(b.i));
    final results = [for (final e in indexed) e.r];
    final remaining = snap.remaining ?? state.remaining;
    final limitReached = snap.limitReached || (remaining != null && remaining <= 0);
    if (snap.done && results.isEmpty) {
      state = AiState(
        status: AiStatus.error,
        requestKey: key,
        error: snap.error ?? 'المساعد مالقاش اقتراحات مناسبة، جرّب تزوّد مكونات',
        open: open,
        combo: combo,
        remaining: remaining,
        limitReached: limitReached,
      );
      return;
    }
    state = AiState(
      status: snap.done ? AiStatus.done : AiStatus.loading,
      requestKey: key,
      results: results,
      pending: snap.pending,
      open: open,
      combo: combo,
      remaining: remaining,
      limitReached: limitReached,
    );
  }

  /// Stops waiting for slow providers: keeps the dishes we have, or shows an error.
  void _stopWaiting(String key, {bool timedOut = false}) {
    if (state.results.isEmpty) {
      state = AiState(
        status: AiStatus.error,
        requestKey: key,
        error: timedOut ? 'المساعد اتأخر قوي، جرّب تاني بعد شوية' : 'حصلت مشكلة',
        open: state.open,
        combo: state.combo,
        remaining: state.remaining,
        limitReached: state.limitReached,
      );
      return;
    }
    state = state.copyWith(status: AiStatus.done, pending: 0);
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
  // "منيو النهارده" keeps the dishes the user added (AI dishes too).
  for (final d in ref.read(menuProvider).dishes) {
    if (d.id == id) return d;
  }
  // "أكلاتي" keeps a copy of every recipe the user cooked.
  for (final c in ref.read(historyProvider).value ?? const <CookedItem>[]) {
    if (c.dishId == id && c.dish != null) return c.dish;
  }
  // "المفضلة" keeps a copy of every hearted recipe.
  for (final d in ref.read(favoritesProvider)) {
    if (d.id == id) return d;
  }
  // "الأكتر طبخاً النهارده" on the home screen (AI dishes too).
  for (final t in ref.read(trendingTodayProvider).value ?? const <TrendingDish>[]) {
    if (t.dish.id == id) return t.dish;
  }
  return null;
}
