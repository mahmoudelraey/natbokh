/**
 * Arabic-friendly search, same rules as the mobile app:
 * ة/ه, أ/إ/آ/ا, ى/ي, ؤ/و, ئ/ي are the same letter, diacritics and tatweel are
 * ignored, and a leading "ال" doesn't matter. So "جبنه" finds "جبنة".
 */
export function normalizeAr(text: string | null | undefined): string {
  return (text ?? '')
    .toLowerCase()
    .replace(/[ً-ٰٟـ]/g, '') // diacritics + tatweel
    .replace(/[أإآٱ]/g, 'ا')
    .replace(/ة/g, 'ه')
    .replace(/ى/g, 'ي')
    .replace(/ؤ/g, 'و')
    .replace(/ئ/g, 'ي')
    .replace(/\s+/g, ' ')
    .trim();
}

function stripAl(word: string): string {
  return word.length > 3 && word.startsWith('ال') ? word.slice(2) : word;
}

/** True when every word of the query appears in one of the fields. */
export function matchesQuery(query: string, ...fields: (string | null | undefined)[]): boolean {
  const words = normalizeAr(query).split(' ').filter(Boolean).map(stripAl);
  if (words.length === 0) return true;
  const haystack = fields.map((f) => normalizeAr(f)).join(' | ');
  return words.every((w) => haystack.includes(w));
}
