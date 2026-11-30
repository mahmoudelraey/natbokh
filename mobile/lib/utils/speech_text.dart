import '../models/dish.dart';
import 'arabic.dart';

/// Turns recipe text into something that sounds natural when read aloud.
/// Same rules as the backend (tts/SpeechText.java), so the phone's voice and
/// the server's Egyptian voice say the same sentence.

const _replace = <String, String>{
  '1/2': 'نص',
  '1/4': 'ربع',
  '3/4': 'تلت أرباع',
  '1/3': 'تلت',
  '½': 'نص',
  '¼': 'ربع',
  '¾': 'تلت أرباع',
  '⅓': 'تلت',
  '⅔': 'تلتين',
  'م.ك': 'معلقة كبيرة',
  'م ك': 'معلقة كبيرة',
  'م.ص': 'معلقة صغيرة',
  'م ص': 'معلقة صغيرة',
  'كجم': 'كيلو',
  '°': ' درجة',
  '&': ' و ',
  '+': ' و ',
};

final _unitGram = RegExp(r'(?<=[\d٠-٩]\s?)(جم|ج)(?![؀-ۿ])');
final _unitMl = RegExp(r'(?<=[\d٠-٩]\s?)مل(?![؀-ۿ])');
final _dashes = RegExp(r'\s*[–—-]\s*');
final _slash = RegExp(r'\s*/\s*');
final _brackets = RegExp(r'[()\[\]{}«»"]');
final _symbols = RegExp(
    r'[*#_~|<>•►✓✔️]|[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]',
    unicode: true);
final _spaces = RegExp(r'\s+');
final _commaRuns = RegExp(r'(\s*،\s*)+');

/// Fractions, unit abbreviations, symbols and dashes become words or pauses.
String cleanSpeech(String raw) {
  var s = raw;
  _replace.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAll(_unitGram, 'جرام');
  s = s.replaceAll(_unitMl, 'ملّي');
  s = s.replaceAll(_brackets, '، ');
  s = s.replaceAll(_symbols, ' ');
  s = s.replaceAll(_dashes, '، ');
  s = s.replaceAll(_slash, ' أو ');
  s = s.replaceAll(_commaRuns, '، ');
  s = s.replaceAll(_spaces, ' ').trim();
  while (s.startsWith('،')) {
    s = s.substring(1).trim();
  }
  while (s.endsWith('،')) {
    s = s.substring(0, s.length - 1).trim();
  }
  return s;
}

String _counted(int n, String one, String two, String few, String many) {
  if (n == 1) return one;
  if (n == 2) return two;
  return '${arNum(n)} ${n <= 10 ? few : many}';
}

/// Egyptian way of saying a duration: دقيقة، دقيقتين، ٣ دقايق، ١٥ دقيقة.
String durationSpeech(int seconds) {
  if (seconds <= 0) return '';
  if (seconds < 60) return _counted(seconds, 'ثانية', 'ثانيتين', 'ثواني', 'ثانية');
  final minutes = (seconds / 60).round();
  return 'حوالي ${_counted(minutes, 'دقيقة', 'دقيقتين', 'دقايق', 'دقيقة')}';
}

/// "الخطوة ٢ من ٥. … المدة حوالي ١٠ دقايق."
String stepSpeech(Dish dish, int index) {
  final step = dish.steps[index];
  final text = cleanSpeech(step.text);
  final end = text.endsWith('.') || text.endsWith('؟') || text.endsWith('!') ? '' : '.';
  final time = durationSpeech(step.seconds);
  return 'الخطوة ${arNum(index + 1)} من ${arNum(dish.steps.length)}. $text$end'
      '${time.isEmpty ? '' : ' المدة $time.'}';
}
