const _arabicDigits = '٠١٢٣٤٥٦٧٨٩';

/// Converts Western digits to Arabic-Indic digits: 45 -> ٤٥, 1.5 -> ١٫٥
String arNum(Object value) {
  return value
      .toString()
      .replaceAllMapped(
        RegExp(r'[0-9]'),
        (m) => _arabicDigits[int.parse(m.group(0)!)],
      )
      .replaceAll('.', '٫');
}

/// Formats a quantity nicely: 2.0 -> "٢", 1.5 -> "١٫٥"
String arQty(double qty) {
  final rounded = (qty * 2).round() / 2;
  return rounded == rounded.roundToDouble()
      ? arNum(rounded.toInt())
      : arNum(rounded);
}

/// 125 seconds -> "٠٢:٠٥"
String arClock(int totalSeconds) {
  final m = (totalSeconds ~/ 60).toString().padLeft(2, '0');
  final s = (totalSeconds % 60).toString().padLeft(2, '0');
  return arNum('$m:$s');
}

final _diacritics = RegExp('[ً-ٰٟـ]'); // تشكيل + ـ
final _spaces = RegExp(r'\s+');

/// Makes Arabic spellings comparable, for search and voice:
/// جبنه = جبنة, ارز = أرز, مكرونه = مكرونة, ذُرة = ذرة, "  لحم   مفروم " = "لحم مفروم".
String normalizeAr(String s) => s
    .replaceAll(_diacritics, '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll('ؤ', 'و')
    .replaceAll('ئ', 'ي')
    .replaceAll(_spaces, ' ')
    .trim()
    .toLowerCase();

/// Does [query] match [text]? Ignores spelling differences and a leading "ال"
/// on each word ("الجبنة" finds "جبنة").
bool arMatches(String text, String query) {
  final q = normalizeAr(query);
  if (q.isEmpty) return true;
  final t = normalizeAr(text);
  if (t.contains(q)) return true;
  final withoutAl = q.split(' ').map((w) => w.startsWith('ال') && w.length > 3 ? w.substring(2) : w).join(' ');
  return withoutAl != q && t.contains(withoutAl);
}
