/// Countries for the phone-number field (Egypt first, the default).
class Country {
  const Country(this.iso, this.name, this.dialCode, this.minDigits, this.maxDigits, this.hint);

  /// ISO 3166 code, e.g. "EG" (used for the flag).
  final String iso;
  final String name;

  /// Without "+", e.g. "20".
  final String dialCode;

  /// Length of the number after the country code (without the leading 0).
  final int minDigits;
  final int maxDigits;
  final String hint;

  /// 🇪🇬 from "EG" (regional indicator letters).
  String get flag => String.fromCharCodes(iso.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 0x41));

  String get plusCode => '+$dialCode';
}

const kCountries = <Country>[
  Country('EG', 'مصر', '20', 10, 10, '10 1234 5678'),
  Country('SA', 'السعودية', '966', 9, 9, '5x xxx xxxx'),
  Country('AE', 'الإمارات', '971', 9, 9, '5x xxx xxxx'),
  Country('KW', 'الكويت', '965', 8, 8, 'xxxx xxxx'),
  Country('QA', 'قطر', '974', 8, 8, 'xxxx xxxx'),
  Country('BH', 'البحرين', '973', 8, 8, 'xxxx xxxx'),
  Country('OM', 'عُمان', '968', 8, 8, 'xxxx xxxx'),
  Country('JO', 'الأردن', '962', 9, 9, '7x xxx xxxx'),
  Country('LB', 'لبنان', '961', 7, 8, 'xx xxx xxx'),
  Country('PS', 'فلسطين', '970', 9, 9, '5x xxx xxxx'),
  Country('SY', 'سوريا', '963', 9, 9, '9xx xxx xxx'),
  Country('IQ', 'العراق', '964', 10, 10, '7xx xxx xxxx'),
  Country('YE', 'اليمن', '967', 9, 9, '7xx xxx xxx'),
  Country('SD', 'السودان', '249', 9, 9, '9x xxx xxxx'),
  Country('LY', 'ليبيا', '218', 9, 9, '9x xxx xxxx'),
  Country('TN', 'تونس', '216', 8, 8, 'xx xxx xxx'),
  Country('DZ', 'الجزائر', '213', 9, 9, '5xx xx xx xx'),
  Country('MA', 'المغرب', '212', 9, 9, '6xx xxx xxx'),
  Country('TR', 'تركيا', '90', 10, 10, '5xx xxx xxxx'),
  Country('GB', 'بريطانيا', '44', 10, 10, '7xxx xxxxxx'),
  Country('DE', 'ألمانيا', '49', 10, 11, '15x xxxxxxxx'),
  Country('FR', 'فرنسا', '33', 9, 9, '6 xx xx xx xx'),
  Country('IT', 'إيطاليا', '39', 9, 10, '3xx xxx xxxx'),
  Country('US', 'أمريكا', '1', 10, 10, '201 555 0123'),
  Country('CA', 'كندا', '1', 10, 10, '204 555 0123'),
];

Country get kDefaultCountry => kCountries.first;

/// Western digits only ("٠١٠" -> "010").
String phoneDigits(String input) {
  final out = StringBuffer();
  for (final r in input.runes) {
    if (r >= 0x30 && r <= 0x39) {
      out.writeCharCode(r);
    } else if (r >= 0x660 && r <= 0x669) {
      out.writeCharCode(0x30 + r - 0x660); // Arabic-Indic
    } else if (r >= 0x6F0 && r <= 0x6F9) {
      out.writeCharCode(0x30 + r - 0x6F0); // Persian
    }
  }
  return out.toString();
}

/// The number to send: "+20" + "1001234567" for "01001234567" with Egypt picked.
/// A number typed with its own "+…" or "00…" keeps its country code.
String fullPhone(Country country, String input) {
  final trimmed = input.trim();
  final digits = phoneDigits(trimmed);
  if (trimmed.startsWith('+')) return '+$digits';
  if (digits.startsWith('00')) return '+${digits.substring(2)}';
  var local = digits;
  // Leading trunk zero (01… in Egypt, 05… in Saudi) is not part of the international number.
  while (local.startsWith('0')) {
    local = local.substring(1);
  }
  // Someone typed the country code too: 201001234567 with Egypt picked.
  if (local.length > country.maxDigits && local.startsWith(country.dialCode)) {
    local = local.substring(country.dialCode.length);
    while (local.startsWith('0')) {
      local = local.substring(1);
    }
  }
  return '${country.plusCode}$local';
}

/// Whether the typed number has the right length for the picked country
/// (or looks like a full international number).
bool phoneLooksValid(Country country, String input) {
  final full = fullPhone(country, input);
  final trimmed = input.trim();
  if (trimmed.startsWith('+') || phoneDigits(trimmed).startsWith('00')) {
    final n = full.length - 1;
    return n >= 8 && n <= 15;
  }
  final local = full.length - country.plusCode.length;
  return local >= country.minDigits && local <= country.maxDigits;
}
