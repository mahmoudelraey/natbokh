import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dish.dart';
import '../services/api_client.dart';
import 'session_state.dart';

/// "المفضلة": dishes the user hearted, newest first.
///
/// Always kept on the phone with a full copy of each recipe (AI dishes still open later,
/// works offline and without a login). When logged in it is also kept on the account, so
/// it survives a reinstall or a new phone: on login the phone's and the account's lists
/// are merged, and every heart after that is sent to the server too.
class FavoritesNotifier extends Notifier<List<Dish>> {
  static const _key = 'favorite_dishes';

  /// Ids un-hearted while the server couldn't be reached: removed there at the next sync.
  static const _pendingRemovals = 'favorite_pending_removals';

  @override
  List<Dish> build() {
    _load();
    ref.listen<Session?>(sessionProvider, (previous, next) {
      if (next != null && previous?.token != next.token) unawaited(sync());
    });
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
    unawaited(added ? _sendAdd(dish) : _sendRemove(dish.id));
    return added;
  }

  void remove(String id) {
    state = [for (final d in state) if (d.id != id) d];
    _save();
    unawaited(_sendRemove(id));
  }

  /// Merges the phone's list with the account's (after login, or when the app opens logged in).
  Future<void> sync() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    final api = ref.read(apiClientProvider);
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList(_pendingRemovals) ?? const <String>[];
      for (final id in pending) {
        await api.removeFavorite(session.token, id);
      }
      await prefs.remove(_pendingRemovals);

      final server = await api.fetchFavorites(session.token);
      final serverIds = {for (final d in server) d.id};
      final onlyHere = [for (final d in state) if (!serverIds.contains(d.id)) d];
      for (final d in onlyHere) {
        await api.addFavorite(session.token, d);
      }
      // Hearted on this phone first (newest), then the account's in its order.
      final ids = {for (final d in onlyHere) d.id};
      state = [...onlyHere, for (final d in server) if (!ids.contains(d.id)) d];
      await _save();
    } on UnauthorizedApiException {
      await ref.read(sessionProvider.notifier).expired();
    } catch (_) {
      // Offline: the next sync (next login or app start) catches up.
    }
  }

  Future<void> _sendAdd(Dish dish) async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    try {
      await ref.read(apiClientProvider).addFavorite(session.token, dish);
    } on UnauthorizedApiException {
      await ref.read(sessionProvider.notifier).expired();
    } catch (_) {
      // Offline: sync() uploads it later (it's still on the phone).
    }
  }

  Future<void> _sendRemove(String id) async {
    final session = ref.read(sessionProvider);
    if (session == null) return;
    try {
      await ref.read(apiClientProvider).removeFavorite(session.token, id);
    } on UnauthorizedApiException {
      await ref.read(sessionProvider.notifier).expired();
    } catch (_) {
      final prefs = await SharedPreferences.getInstance();
      final pending = {...?prefs.getStringList(_pendingRemovals), id};
      await prefs.setStringList(_pendingRemovals, pending.toList());
    }
  }
}

final favoritesProvider = NotifierProvider<FavoritesNotifier, List<Dish>>(FavoritesNotifier.new);
