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

/// Does [query] match [text]? Ignores spelling differences, a leading "ال" on any
/// word ("الجبنة" finds "جبنة"), the order of the words, and one wrong letter in
/// words of 4 letters or more ("مصقعة" and "مسقعه" find "مسقعة").
bool arMatches(String text, String query) {
  final q = normalizeAr(query);
  if (q.isEmpty) return true;
  final t = normalizeAr(text);
  if (t.contains(q)) return true;
  final typed = _words(q);
  final words = _words(t);
  return typed.isNotEmpty && typed.every((w) => words.any((x) => _wordMatches(x, w)));
}

/// Words without a leading "ال" or "بال" ("بالفراخ" is فراخ; short words stay as they are).
List<String> _words(String normalized) => [
      for (final w in normalized.split(' '))
        if (w.isNotEmpty)
          w.startsWith('بال') && w.length > 4
              ? w.substring(3)
              : w.startsWith('ال') && w.length > 3
                  ? w.substring(2)
                  : w
    ];

/// [typed] is [word] or its start (still typing), allowing one wrong letter from 4 letters on.
bool _wordMatches(String word, String typed) {
  if (word.startsWith(typed)) return true;
  if (typed.length < 4) return false;
  return _withinOne(word, typed) ||
      (word.length > typed.length && _withinOne(word.substring(0, typed.length), typed));
}

/// At most one letter added, removed or changed.
bool _withinOne(String a, String b) {
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0, j = 0, edits = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (++edits > 1) return false;
    if (a.length > b.length) {
      i++;
    } else if (b.length > a.length) {
      j++;
    } else {
      i++;
      j++;
    }
  }
  return edits + (a.length - i) + (b.length - j) <= 1;
}
