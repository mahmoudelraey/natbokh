import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../data/mock_data.dart';
import '../utils/arabic.dart';

/// A problem the user should see (no mic permission, nothing heard…), in Arabic.
class RecognizerException implements Exception {
  const RecognizerException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Turns the user's voice into text. Only the text is used (parseIngredients):
/// no audio is sent to our server.
abstract class IngredientRecognizer {
  /// Listens until the user stops talking (or [stop]) and returns what was said.
  /// [onPartial] gets the words live while they speak.
  Future<String> listen({void Function(String partial)? onPartial});

  Future<void> stop();
}

/// The phone's own speech recognition (Google on Android, Apple on iOS, the
/// browser on web) via the free `speech_to_text` package, in Egyptian Arabic.
class SpeechIngredientRecognizer implements IngredientRecognizer {
  final SpeechToText _speech = SpeechToText();
  bool _available = false;
  String? _localeId;
  Completer<String>? _current;
  String _last = '';

  Future<void> _init() async {
    if (_available) return;
    _available = await _speech.initialize(onStatus: _onStatus, onError: _onError);
    if (_available) _localeId = await _pickArabicLocale();
  }

  /// Egyptian Arabic if the phone has it, else any Arabic, else ar-EG anyway.
  Future<String> _pickArabicLocale() async {
    try {
      final ids = (await _speech.locales()).map((l) => l.localeId).toList();
      String norm(String id) => id.toLowerCase().replaceAll('-', '_');
      for (final id in ids) {
        if (norm(id) == 'ar_eg') return id;
      }
      for (final id in ids) {
        if (norm(id).startsWith('ar')) return id;
      }
    } catch (_) {}
    return 'ar_EG';
  }

  @override
  Future<String> listen({void Function(String partial)? onPartial}) async {
    await _init();
    if (!_available) {
      throw const RecognizerException(
          'مش قادرين نستخدم المايك. اسمح للتطبيق بالمايك من الإعدادات، أو اختار المكونات بنفسك.');
    }
    if (_speech.isListening) await _speech.stop();
    _last = '';
    final done = _current = Completer<String>();
    await _speech.listen(
      onResult: (r) {
        _last = r.recognizedWords;
        onPartial?.call(_last);
        if (r.finalResult) _finish();
      },
      localeId: _localeId,
      listenFor: const Duration(seconds: 20),
      pauseFor: const Duration(seconds: 3),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: ListenMode.dictation,
      ),
    );
    return done.future.timeout(const Duration(seconds: 25), onTimeout: () {
      _speech.stop();
      return _last;
    });
  }

  @override
  Future<void> stop() async {
    if (_speech.isListening) await _speech.stop();
  }

  void _finish([Object? error]) {
    final c = _current;
    if (c == null || c.isCompleted) return;
    _current = null;
    if (error != null && _last.trim().isEmpty) {
      c.completeError(error);
    } else {
      c.complete(_last);
    }
  }

  // "done" comes after the final result ("notListening" can come before it).
  void _onStatus(String status) {
    if (status == 'done') _finish();
  }

  void _onError(SpeechRecognitionError e) => _finish(RecognizerException(_message(e.errorMsg)));

  static String _message(String code) => switch (code) {
        'error_no_match' || 'error_speech_timeout' => 'مسمعتش حاجة واضحة. قرّب الموبايل وجرّب تاني.',
        'error_permission' || 'error_insufficient_permissions' || 'not-allowed' =>
          'محتاجين إذن المايك. اسمح بيه من إعدادات الموبايل.',
        'error_network' || 'error_network_timeout' || 'network' => 'التعرف على الصوت محتاج إنترنت.',
        'error_language_not_supported' || 'error_language_unavailable' =>
          'العربي مش متاح للتعرف على الصوت على الموبايل ده.',
        'error_busy' => 'المايك مشغول، جرّب كمان ثانية.',
        _ => 'حصلت مشكلة في المايك، جرّب تاني.',
      };
}

String _normalize(String s) => normalizeAr(s);

/// Finds known ingredients inside free Arabic text.
/// "عندي دجاج وأرز" -> {فراخ, رز}
/// [synonyms] comes from the catalog (backend aliases or the offline list).
Set<String> parseIngredients(String text, [Map<String, String>? synonyms]) {
  final normalized = _normalize(text);
  final found = <String>{};
  (synonyms ?? kSynonyms).forEach((word, canonical) {
    if (normalized.contains(_normalize(word))) found.add(canonical);
  });
  return found;
}
