import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../models/dish.dart';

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
  const AiJobItem(this.source, this.suggestion);

  final String source;
  final AiSuggestion suggestion;

  /// Small tag on the card, or null for brand-new AI dishes.
  String? get tag => switch (source) {
        'trusted' => 'مجرَّبة',
        'saved' => 'محفوظة',
        _ => null,
      };

  factory AiJobItem.fromJson(Map<String, dynamic> j) => AiJobItem(
        (j['source'] as String?) ?? 'ai',
        AiSuggestion.fromJson(j['suggestion'] as Map<String, dynamic>),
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
  });

  final String id;
  final bool done;
  final int pending;
  final List<AiJobItem> results;

  /// Generic message when everything finished without a dish.
  final String? error;

  factory AiJobSnapshot.fromJson(Map<String, dynamic> j) => AiJobSnapshot(
        id: j['id'] as String,
        done: j['done'] as bool? ?? false,
        pending: (j['pending'] as num?)?.toInt() ?? 0,
        results: [
          for (final r in (j['results'] as List? ?? const []))
            AiJobItem.fromJson(r as Map<String, dynamic>)
        ],
        error: j['error'] as String?,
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

  /// Starts an AI job. [fresh] skips the server cache ("اقتراحات تانية").
  Future<AiJobSnapshot> startAiJob({
    required Set<String> ingredients,
    required Mood mood,
    required Meal meal,
    bool fresh = false,
  }) async {
    final http.Response res;
    try {
      res = await _client
          .post(
            Uri.parse('$baseUrl/api/v1/ai/jobs?fresh=$fresh'),
            headers: {
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode({
              'ingredients': ingredients.toList(),
              'mood': mood.name.toUpperCase(),
              'meal': meal.name.toUpperCase(),
            }),
          )
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw ApiException('مش قادرين نوصل للسيرفر');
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

class ApiException implements Exception {
  ApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());
