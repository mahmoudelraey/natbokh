import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Thrown when the phone can't read Arabic aloud.
class SpeakerException implements Exception {
  const SpeakerException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Reads cooking steps aloud in Arabic (the "صوت" button in cook mode).
/// Uses the phone's own text-to-speech, so it's free and works offline once
/// an Arabic voice is installed.
class StepSpeaker {
  StepSpeaker({FlutterTts? tts}) : _tts = tts ?? FlutterTts();

  static const _prefKey = 'cook_voice_on';

  /// Egyptian first, then any Arabic voice the phone has.
  static const _languages = ['ar-EG', 'ar-SA', 'ar-AE', 'ar'];

  final FlutterTts _tts;
  bool _ready = false;

  /// Whether the user left the voice on last time.
  static Future<bool> savedChoice() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefKey) ?? false;
  }

  static Future<void> saveChoice(bool on) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, on);
  }

  Future<void> _init() async {
    if (_ready) return;
    String? language;
    for (final l in _languages) {
      try {
        final ok = await _tts.isLanguageAvailable(l);
        if (ok == true || ok == 1) {
          language = l;
          break;
        }
      } catch (_) {
        // Some engines don't support the check: try setting it below.
      }
    }
    language ??= _languages.first;
    final result = await _tts.setLanguage(language);
    if (result == 0) {
      throw const SpeakerException(
          'الموبايل مفيهوش صوت عربي. نزّل "العربية" من إعدادات تحويل النص لكلام');
    }
    await _tts.setSpeechRate(0.45); // a bit slower: hands are busy cooking
    await _tts.setPitch(1.0);
    await _tts.setVolume(1.0);
    _ready = true;
  }

  /// Stops whatever is being read and reads [text].
  Future<void> say(String text) async {
    await _init();
    await _tts.stop();
    await _tts.speak(text);
  }

  Future<void> stop() async {
    if (_ready) await _tts.stop();
  }
}
