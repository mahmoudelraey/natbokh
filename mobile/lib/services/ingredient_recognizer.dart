import '../data/mock_data.dart';
import '../utils/arabic.dart';

/// Turns the user's voice into text.
///
/// Replace [MockIngredientRecognizer] with an implementation based on the
/// `speech_to_text` package (on-device, free, supports Arabic: localeId 'ar-SA'
/// or 'ar-EG'). Only the text goes to [parseIngredients] — no server cost.
abstract class IngredientRecognizer {
  Future<String> listen();
}

class MockIngredientRecognizer implements IngredientRecognizer {
  @override
  Future<String> listen() async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    return 'عندي فراخ ورز وطماطم، وشوية بيض وبطاطس';
  }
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
