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
  /// Keeps listening until [stop] is called (pauses in speech don't end it) and
  /// returns everything that was said. [onPartial] gets the text live.
  Future<String> listen({void Function(String partial)? onPartial});

  /// Ends listening; the [listen] future then completes with the full text.
  Future<void> stop();
}

/// The phone's own speech recognition (Google on Android, Apple on iOS, the
/// browser on web) via the free `speech_to_text` package, in Egyptian Arabic.
///
/// The phone stops recognizing by itself after a few seconds of silence, so a
/// new round starts automatically until the user taps stop, and the words of
/// every round are joined together.
class SpeechIngredientRecognizer implements IngredientRecognizer {
  /// Only a safety net if the user forgets the mic on (battery).
  static const _safetyLimit = Duration(minutes: 10);

  final SpeechToText _speech = SpeechToText();
  bool _available = false;
  String? _localeId;

  Completer<String>? _session;
  void Function(String partial)? _onPartial;
  Timer? _safetyTimer;
  bool _wanted = false; // the user wants the mic on
  bool _restartScheduled = false;
  int _failuresInARow = 0;

  /// Text of finished rounds, and of the round in progress.
  String _committed = '';
  String _current = '';

  String get _text => _join(_committed, _current);

  static String _join(String a, String b) {
    final x = a.trim(), y = b.trim();
    if (x.isEmpty) return y;
    if (y.isEmpty) return x;
    return '$x $y';
  }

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
    _committed = '';
    _current = '';
    _failuresInARow = 0;
    _onPartial = onPartial;
    _wanted = true;
    final session = _session = Completer<String>();
    _safetyTimer?.cancel();
    _safetyTimer = Timer(_safetyLimit, stop);
    await _startRound();
    return session.future;
  }

  @override
  Future<void> stop() async {
    if (!_wanted && _session == null) return;
    _wanted = false;
    _safetyTimer?.cancel();
    if (_speech.isListening) await _speech.stop();
    // The last words arrive just after stopping.
    await Future<void>.delayed(const Duration(milliseconds: 450));
    _commitRound();
    _complete();
  }

  Future<void> _startRound() async {
    _restartScheduled = false;
    if (!_wanted || _speech.isListening) return;
    try {
      await _speech.listen(
        onResult: (r) {
          final words = r.recognizedWords;
          // Some phones keep the round open after a pause and then report only
          // the new words ("بطاطس" instead of "لحمه رز بطاطس"): keep the old ones.
          if (isNewSegment(_current, words)) _commitRound();
          _current = words;
          _failuresInARow = 0;
          _onPartial?.call(_text);
          if (r.finalResult) _commitRound();
        },
        localeId: _localeId,
        // Long limits; on Android the phone still ends a round after a pause,
        // and the next round starts by itself (see _onStatus).
        listenFor: _safetyLimit,
        pauseFor: const Duration(seconds: 30),
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
        ),
      );
    } catch (_) {
      _scheduleRestart(failed: true);
    }
  }

  void _commitRound() {
    final current = _current.trim();
    _current = '';
    if (current.isEmpty) return;
    // The final result can repeat what a pause already saved: don't add it twice.
    if (normalizeAr(_committed).endsWith(normalizeAr(current))) return;
    _committed = _join(_committed, current);
  }

  /// True when [next] is a fresh start rather than a longer/corrected version of
  /// [previous]: it no longer contains the first word that was heard.
  /// "لحمه رز" → "لحمة رز بطاطس": same round. "لحمه رز" → "بطاطس": new round.
  static bool isNewSegment(String previous, String next) {
    final p = normalizeAr(previous).trim();
    final n = normalizeAr(next).trim();
    if (p.isEmpty || n.isEmpty) return false;
    final first = p.split(RegExp(r'\s+')).first;
    return !n.contains(first);
  }

  void _scheduleRestart({bool failed = false}) {
    if (!_wanted || _restartScheduled) return;
    if (failed && ++_failuresInARow > 5) {
      _wanted = false;
      _complete(const RecognizerException('المايك وقف لوحده، اضغط عليه تاني.'));
      return;
    }
    _restartScheduled = true;
    Future<void>.delayed(Duration(milliseconds: failed ? 700 : 250), _startRound);
  }

  void _complete([Object? error]) {
    final c = _session;
    if (c == null || c.isCompleted) return;
    _session = null;
    _safetyTimer?.cancel();
    if (error != null && _text.isEmpty) {
      c.completeError(error);
    } else {
      c.complete(_text);
    }
  }

  // A round ended (pause in speech): keep its words and start the next one.
  void _onStatus(String status) {
    if (status == 'done' || status == 'notListening') {
      _commitRound();
      _scheduleRestart();
    }
  }

  void _onError(SpeechRecognitionError e) {
    final code = e.errorMsg;
    // Silence or nothing understood: just listen again.
    const transient = {
      'error_no_match',
      'error_speech_timeout',
      'no-speech',
      'error_client',
      'error_busy',
      'aborted',
    };
    if (transient.contains(code)) {
      _commitRound();
      _scheduleRestart(failed: code == 'error_busy' || code == 'error_client');
      return;
    }
    // Permission, language or network problems: stop and tell the user.
    _wanted = false;
    _complete(RecognizerException(_message(code)));
  }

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
  final words = {for (final e in (synonyms ?? kSynonyms).entries) _normalize(e.key): e.value}..remove('');
  final found = <String>{};
  words.forEach((word, canonical) {
    // "موز" is not in "موزة ضاني": skip half a word where a longer name starts.
    for (var at = normalized.indexOf(word); at >= 0; at = normalized.indexOf(word, at + 1)) {
      final end = at + word.length;
      final halfWord = end < normalized.length && normalized[end] != ' ';
      if (halfWord && words.keys.any((w) => w.length > word.length && normalized.startsWith(w, at))) continue;
      found.add(canonical);
      break;
    }
  });
  return found;
}
