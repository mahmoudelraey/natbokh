import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/dish.dart';
import 'device_id.dart';

/// Backend address. Override per run:
///   flutter run -d chrome --dart-define=API_URL=http://localhost:8080
///   flutter run (Android emulator) --dart-define=API_URL=http://10.0.2.2:8080
///   flutter run (real phone)       --dart-define=API_URL=http://<your PC's IP>:8080
const kApiBaseUrl =
    String.fromEnvironment('API_URL', defaultValue: 'http://localhost:8080');

/// A dish suggested by the AI, plus what the user is missing for it.
class AiSuggestion {
  const AiSuggestion(this.dish, this.missing);

  final Dish dish;
  final List<String> missing;

  factory AiSuggestion.fromJson(Map<String, dynamic> j) => AiSuggestion(
        Dish.fromJson(j['dish'] as Map<String, dynamic>),
        [for (final m in (j['missing'] as List? ?? const [])) m as String],
      );
}

/// A dish from the AI. [source]: "ai" (new), "saved" (from an earlier answer)
/// or "trusted" (people cooked it and liked it). Which AI service wrote it is
/// never sent to the app.
class AiJobItem {
  const AiJobItem(this.source, this.suggestion, {this.meal, this.course});

  final String source;
  final AiSuggestion suggestion;

  /// Full meals ("اقترح منيو كامل"): dishes with the same number are one meal.
  final int? meal;

  /// Full meals: شوربة، طبق رئيسي، طبق جانبي…
  final String? course;

  /// Small tag on the card, or null for brand-new AI dishes.
  String? get tag => switch (source) {
        'trusted' => 'مجرَّبة',
        'saved' => 'محفوظة',
        _ => null,
      };

  factory AiJobItem.fromJson(Map<String, dynamic> j) => AiJobItem(
        (j['source'] as String?) ?? 'ai',
        AiSuggestion.fromJson(j['suggestion'] as Map<String, dynamic>),
        meal: (j['meal'] as num?)?.toInt(),
        course: j['course'] as String?,
      );
}

/// State of an AI job: the backend asks several AI services at once and adds
/// dishes as each one answers. [pending] = how many are still working.
class AiJobSnapshot {
  const AiJobSnapshot({
    required this.id,
    required this.done,
    required this.pending,
    required this.results,
    this.error,
    this.remaining,
    this.limitReached = false,
  });

  final String id;
  final bool done;
  final int pending;
  final List<AiJobItem> results;

  /// Generic message when everything finished without a dish.
  final String? error;

  /// AI requests this phone has left today (null when not counted).
  final int? remaining;

  /// Today's limit was reached: only saved dishes were shown.
  final bool limitReached;

  factory AiJobSnapshot.fromJson(Map<String, dynamic> j) => AiJobSnapshot(
        id: j['id'] as String,
        done: j['done'] as bool? ?? false,
        pending: (j['pending'] as num?)?.toInt() ?? 0,
        results: [
          for (final r in (j['results'] as List? ?? const []))
            AiJobItem.fromJson(r as Map<String, dynamic>)
        ],
        error: j['error'] as String?,
        remaining: (j['remaining'] as num?)?.toInt(),
        limitReached: j['limitReached'] as bool? ?? false,
      );
}

class ApiClient {
  ApiClient({http.Client? client, this.baseUrl = kApiBaseUrl})
      : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  Future<List<Dish>> fetchDishes() async {
    final list = await _getList('/api/v1/dishes');
    return [for (final j in list) Dish.fromJson(j as Map<String, dynamic>)];
  }

  Future<List<IngredientInfo>> fetchIngredients() async {
    final list = await _getList('/api/v1/ingredients');
    return [
      for (final j in list) IngredientInfo.fromJson(j as Map<String, dynamic>)
    ];
  }

  /// Uploaded pictures of the Home ingredient groups: code (PROTEIN…) -> address.
  /// Groups without a picture are left out.
  Future<Map<String, String>> fetchCategoryImages() async {
    final list = await _getList('/api/v1/categories');
    return {
      for (final j in list)
        if ((j as Map<String, dynamic>)['image'] case final String image when image.isNotEmpty)
          j['code'] as String: image,
    };
  }

  /// Starts an AI job. [fresh] skips the server cache ("اقتراحات تانية").
  /// [exclude]: dish names already on screen ("اقتراحات أكتر").
  /// Throws [AiLimitException] when this phone used today's AI requests.
  Future<AiJobSnapshot> startAiJob({
    required Set<String> ingredients,
    required Mood mood,
    required Meal meal,
    bool fresh = false,
    List<String> exclude = const [],
    bool combo = false,
  }) async {
    final device = await deviceId();
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$baseUrl/api/v1/ai/jobs?fresh=$fresh'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
              // Counts this phone's daily AI requests on the server.
              'X-Device-Id': device,
            },
            body: jsonEncode({
              'ingredients': ingredients.toList(),
              'mood': mood.name.toUpperCase(),
              'meal': meal.name.toUpperCase(),
              if (exclude.isNotEmpty) 'exclude': exclude.take(60).toList(),
              if (combo) 'combo': true,
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException('مش قادرين نوصل للسيرفر');
    }
    if (res.statusCode == 429) {
      String message = 'خلصت اقتراحات الذكاء الاصطناعي بتاعة النهارده، ارجع بكرة ✨';
      try {
        final detail = (jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      } catch (_) {}
      throw AiLimitException(message);
    }
    return AiJobSnapshot.fromJson(_jsonOrThrow(res) as Map<String, dynamic>);
  }

  /// Latest state of an AI job (poll this until `done`).
  Future<AiJobSnapshot> fetchAiJob(String id) async {
    final http.Response res;
    try {
      res = await _client
          .get(Uri.parse('$baseUrl/api/v1/ai/jobs/$id'),
              headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      throw ApiException('مش قادرين نوصل للسيرفر');
    }
    return AiJobSnapshot.fromJson(_jsonOrThrow(res) as Map<String, dynamic>);
  }

  /// "الأكلة نجحت معاك؟" for an AI dish. Best effort: errors are ignored, the
  /// user never waits for it.
  Future<void> sendAiFeedback({
    required String dishId,
    required String deviceId,
    required bool completed,
    required int seconds,
    bool? liked,
  }) async {
    try {
      await _client
          .post(
            Uri.parse('$baseUrl/api/v1/ai/dishes/${Uri.encodeComponent(dishId)}/feedback'),
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({
              'deviceId': deviceId,
              'completed': completed,
              'seconds': seconds,
              'liked': liked,
            }),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Offline or old backend: nothing to do.
    }
  }

  /// Decodes a JSON body, or throws the Arabic ProblemDetail "detail".
  dynamic _jsonOrThrow(http.Response res) {
    final body = utf8.decode(res.bodyBytes);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      String message = 'المساعد الذكي مش متاح دلوقتي';
      try {
        final detail = (jsonDecode(body) as Map<String, dynamic>)['detail'];
        if (detail is String && detail.isNotEmpty) message = detail;
      } catch (_) {}
      throw ApiException(message);
    }
    return jsonDecode(body);
  }

  // ---- account: mobile-number login and "أكلاتي" ----

  Map<String, String> _auth(String token) => {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=utf-8',
        'Authorization': 'Bearer $token',
      };

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(const Duration(seconds: 10));
    } catch (_) {
      throw ApiException('مش قادرين نوصل للسيرفر، اتأكد من النت');
    }
  }

  /// 401 means the login is gone (logged out elsewhere, account deleted).
  dynamic _accountJson(http.Response res) {
    if (res.statusCode == 401) throw const UnauthorizedApiException();
    return _jsonOrThrow(res);
  }

  Future<LoginResult> login({required String phone, String? name}) async {
    final res = await _send(_client.post(
      Uri.parse('$baseUrl/api/v1/auth/login'),
      headers: {'Accept': 'application/json', 'Content-Type': 'application/json; charset=utf-8'},
      body: jsonEncode({'phone': phone, if (name != null && name.trim().isNotEmpty) 'name': name.trim()}),
    ));
    return LoginResult.fromJson(_jsonOrThrow(res) as Map<String, dynamic>);
  }

  Future<void> logout(String token) async {
    try {
      await _client
          .post(Uri.parse('$baseUrl/api/v1/auth/logout'), headers: _auth(token))
          .timeout(const Duration(seconds: 6));
    } catch (_) {
      // Logging out locally is enough.
    }
  }

  Future<void> deleteAccount(String token) async {
    final res = await _send(_client.delete(Uri.parse('$baseUrl/api/v1/me'), headers: _auth(token)));
    if (res.statusCode == 401) return; // already gone
    if (res.statusCode != 204) _jsonOrThrow(res);
  }

  /// Dishes cooked in the last two weeks, newest first.
  Future<List<CookedItem>> fetchCooked(String token) async {
    final res = await _send(_client.get(Uri.parse('$baseUrl/api/v1/me/cooked'), headers: _auth(token)));
    final items = (_accountJson(res) as Map<String, dynamic>)['items'] as List? ?? const [];
    return [for (final j in items) CookedItem.fromJson(j as Map<String, dynamic>)];
  }

  /// Saves a dish the user finished cooking. The recipe copy is sent for AI
  /// dishes, in case the server never saved that one.
  Future<CookedItem> recordCooked(String token, Dish dish) async {
    final res = await _send(_client.post(
      Uri.parse('$baseUrl/api/v1/me/cooked'),
      headers: _auth(token),
      body: jsonEncode({'dishId': dish.id, if (dish.id.startsWith('ai-')) 'dish': dish.toJson()}),
    ));
    return CookedItem.fromJson(_accountJson(res) as Map<String, dynamic>);
  }

  /// Not logged in: counts the cook on "الأكتر طبخاً النهارده" only (once per
  /// phone per dish per day), by this install's anonymous id.
  Future<void> recordAnonymousCook(Dish dish) async {
    final res = await _send(_client.post(
      Uri.parse('$baseUrl/api/v1/cooked'),
      headers: {
        'Content-Type': 'application/json; charset=utf-8',
        'X-Device-Id': await deviceId(),
      },
      body: jsonEncode({'dishId': dish.id, if (dish.id.startsWith('ai-')) 'dish': dish.toJson()}),
    ));
    if (res.statusCode >= 300) throw ApiException('anonymous cook ${res.statusCode}');
  }

  Future<void> deleteCooked(String token, int id) async {
    final res = await _send(_client.delete(Uri.parse('$baseUrl/api/v1/me/cooked/$id'), headers: _auth(token)));
    if (res.statusCode == 204 || res.statusCode == 404) return;
    _accountJson(res);
  }

  /// "الأكتر طبخاً النهارده": dishes most people cooked today, most first.
  Future<List<TrendingDish>> fetchTrendingToday() async {
    final list = await _getList('/api/v1/cooked/today');
    final out = <TrendingDish>[];
    for (final j in list) {
      try {
        out.add(TrendingDish.fromJson(j as Map<String, dynamic>));
      } catch (_) {
        // Skip a dish this app version can't read.
      }
    }
    return out;
  }

  /// Egyptian voice (mp3) for one cook-mode step, or null when the server has
  /// no voice right now (the app then uses the phone's own voice).
  Future<Uint8List?> fetchStepAudio(String dishId, int index) =>
      _getAudio('/api/v1/tts/dishes/${Uri.encodeComponent(dishId)}/steps/$index');

  /// Fixed sentences: "time-up", "done".
  Future<Uint8List?> fetchPhraseAudio(String name) =>
      _getAudio('/api/v1/tts/phrases/${Uri.encodeComponent(name)}');

  Future<Uint8List?> _getAudio(String path) async {
    try {
      final res = await _client
          .get(Uri.parse('$baseUrl$path'), headers: {'Accept': 'audio/mpeg'})
          // First time a step is generated on the server it takes a moment.
          .timeout(const Duration(seconds: 12));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) return res.bodyBytes;
      return null; // 204 = no server voice, 404 = unknown dish/step
    } catch (_) {
      return null; // offline or slow: fall back to the phone's voice
    }
  }

  Future<List<dynamic>> _getList(String path) async {
    final res = await _client
        .get(Uri.parse('$baseUrl$path'), headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) {
      throw ApiException('GET $path -> ${res.statusCode}');
    }
    // Decode as UTF-8 explicitly so Arabic text is never garbled.
    return jsonDecode(utf8.decode(res.bodyBytes)) as List<dynamic>;
  }
}

class LoginResult {
  const LoginResult({required this.token, required this.phone, this.name});

  final String token;
  final String phone;
  final String? name;

  factory LoginResult.fromJson(Map<String, dynamic> j) {
    final user = j['user'] as Map<String, dynamic>? ?? const {};
    return LoginResult(
      token: j['token'] as String,
      phone: user['phone'] as String? ?? '',
      name: user['name'] as String?,
    );
  }
}

/// One dish in "أكلاتي".
class CookedItem {
  const CookedItem({
    required this.id,
    required this.dishId,
    required this.dishName,
    required this.cookedAt,
    this.dish,
  });

  final int id;
  final String dishId;
  final String dishName;

  /// Local time on the phone.
  final DateTime cookedAt;

  /// Copy of the recipe when it was cooked (opens even if the dish was removed).
  final Dish? dish;

  factory CookedItem.fromJson(Map<String, dynamic> j) {
    Dish? dish;
    final raw = j['dish'];
    if (raw is Map<String, dynamic>) {
      try {
        dish = Dish.fromJson(raw);
      } catch (_) {}
    }
    return CookedItem(
      id: (j['id'] as num).toInt(),
      dishId: j['dishId'] as String,
      dishName: j['dishName'] as String? ?? dish?.name ?? '',
      cookedAt: DateTime.parse(j['cookedAt'] as String).toLocal(),
      dish: dish,
    );
  }
}

/// One dish on "الأكتر طبخاً النهارده". [cooks] = how many people cooked it today.
class TrendingDish {
  const TrendingDish(this.dish, this.cooks);

  final Dish dish;
  final int cooks;

  factory TrendingDish.fromJson(Map<String, dynamic> j) => TrendingDish(
        Dish.fromJson(j['dish'] as Map<String, dynamic>),
        (j['cooks'] as num?)?.toInt() ?? 0,
      );
}

class UnauthorizedApiException implements Exception {
  const UnauthorizedApiException();

  @override
  String toString() => 'سجّل دخولك تاني';
}

/// This phone used today's AI requests (HTTP 429).
class AiLimitException extends ApiException {
  AiLimitException(super.message);
}

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
