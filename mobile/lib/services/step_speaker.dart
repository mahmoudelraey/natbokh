import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/dish.dart';
import '../utils/speech_text.dart';
import 'api_client.dart';

/// Thrown when the phone can't read Arabic aloud.
class SpeakerException implements Exception {
  const SpeakerException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads cooking steps aloud (the "صوت" button in cook mode).
///
/// 1. The server's Egyptian voice (Azure, generated once per step and reused).
/// 2. If the server has no voice right now, or the phone is offline: the
///    phone's own text-to-speech, using its best Arabic voice.
class StepSpeaker {
  StepSpeaker({ApiClient? api, FlutterTts? tts, AudioPlayer? player})
      : _api = api,
        _tts = tts ?? FlutterTts(),
        _player = player ?? AudioPlayer();

  static const _prefKey = 'cook_voice_on';

  /// After the server says "no voice", don't ask it again for a while.
  static const _serverRetryAfter = Duration(minutes: 10);

  final ApiClient? _api;
  final FlutterTts _tts;
  final AudioPlayer _player;

  /// mp3s already downloaded in this cook session (prefetched next step too).
  final Map<String, Future<Uint8List?>> _audio = {};
  DateTime _serverOffUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool _ttsReady = false;

  /// Bumped on every new sentence, so a slow download never plays an old step.
  int _turn = 0;

  /// Whether the user left the voice on last time.
  static Future<bool> savedChoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? false;
  }

  static Future<void> saveChoice(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, on);
  }

  // ---- public ----

  Future<void> sayStep(Dish dish, int index) => _say(
        key: 'step:${dish.id}:$index',
        download: (api) => api.fetchStepAudio(dish.id, index),
        fallbackText: stepSpeech(dish, index),
      );

  Future<void> sayPhrase(String name, String text) => _say(
        key: 'phrase:$name',
        download: (api) => api.fetchPhraseAudio(name),
        fallbackText: text,
      );

  /// Downloads a step in the background so it plays instantly later.
  void prefetchStep(Dish dish, int index) {
    if (index < 0 || index >= dish.steps.length) return;
    _fetch('step:${dish.id}:$index', (api) => api.fetchStepAudio(dish.id, index));
  }

  Future<void> stop() async {
    _turn++;
    await _player.stop();
    if (_ttsReady) await _tts.stop();
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }

  // ---- internals ----

  Future<void> _say({
    required String key,
    required Future<Uint8List?> Function(ApiClient api) download,
    required String fallbackText,
  }) async {
    final turn = ++_turn;
    await _player.stop();
    if (_ttsReady) await _tts.stop();

    final mp3 = await _fetch(key, download);
    if (turn != _turn) return; // the user moved on while downloading

    if (mp3 != null) {
      try {
        await _player.play(BytesSource(mp3, mimeType: 'audio/mpeg'));
        return;
      } catch (_) {
        // Can't play it on this phone: use the phone's own voice below.
      }
    }
    if (turn != _turn) return;
    await _speakWithPhone(fallbackText);
  }

  Future<Uint8List?> _fetch(String key, Future<Uint8List?> Function(ApiClient api) download) {
    final api = _api;
    if (api == null || DateTime.now().isBefore(_serverOffUntil)) return Future.value(null);
    return _audio.putIfAbsent(key, () async {
      final bytes = await download(api);
      if (bytes == null) {
        _audio.remove(key); // try again later
        _serverOffUntil = DateTime.now().add(_serverRetryAfter);
      }
      return bytes;
    });
  }

  Future<void> _speakWithPhone(String text) async {
    await _initTts();
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    final voice = await _bestArabicVoice();
    if (voice != null) {
      await _tts.setVoice({'name': voice['name']!, 'locale': voice['locale']!});
    } else {
      final result = await _tts.setLanguage('ar');
      if (result == 0) {
        throw const SpeakerException(
            'الموبايل مفيهوش صوت عربي. نزّل "العربية" من إعدادات تحويل النص لكلام');
      }
    }
    await _tts.setSpeechRate(0.45); // a bit slower: hands are busy cooking
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
    _ttsReady = true;
  }

  /// Egyptian first, then the best-quality Arabic voice installed on the phone.
  Future<Map<String, String>?> _bestArabicVoice() async {
    List<dynamic> voices;
    try {
      voices = (await _tts.getVoices) as List<dynamic>? ?? const [];
    } catch (_) {
      return null;
    }
    Map<String, String>? best;
    var bestScore = -1;
    for (final v in voices) {
      if (v is! Map) continue;
      final name = '${v['name'] ?? ''}';
      final locale = '${v['locale'] ?? ''}'.replaceAll('_', '-').toLowerCase();
      if (name.isEmpty || !(locale.startsWith('ar') || name.toLowerCase().startsWith('ar'))) continue;
      final score = voiceScore(name: name, locale: locale, quality: v['quality'], network: v['network_required']);
      if (score > bestScore) {
        bestScore = score;
        best = {'name': name, 'locale': '${v['locale']}'};
      }
    }
    return best;
  }
}

/// Higher is better. Exposed for tests.
int voiceScore({required String name, required String locale, Object? quality, Object? network}) {
  var score = 10;
  final n = name.toLowerCase();
  if (locale.startsWith('ar-eg') || n.contains('arz')) score += 100; // Egyptian
  final q = '$quality'.toLowerCase();
  if (q.contains('premium')) {
    score += 40;
  } else if (q.contains('enhanced')) {
    score += 30;
  } else {
    final numeric = int.tryParse(q);
    if (numeric != null && numeric >= 400) score += 25; // Android: 400 high, 500 very high
  }
  // Google's network voices sound better (they need internet, which the server
  // voice also needs, so that's fine as a fallback).
  if (n.contains('network') || '$network' == 'true' || '$network' == '1') score += 5;
  return score;
}
