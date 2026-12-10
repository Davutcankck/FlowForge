/// Modelin ham metin cevabından geçerli seçenek indeksini ayıklar (SDD 14.3 & NFR-08).
class ResponseParser {
  const ResponseParser();

  static final RegExp _firstIntPattern = RegExp(r'-?\d+');

  /// Ham cevaptaki ilk tamsayıyı bulur; `[0, optionCount)` aralığında değilse
  /// veya sayı yoksa `null` döner (asla istisna fırlatmaz).
  int? parseOptionIndex(String rawResponse, {required int optionCount}) {
    if (optionCount <= 0) return null;

    final match = _firstIntPattern.firstMatch(rawResponse);
    if (match == null) return null;

    final parsed = int.tryParse(match.group(0)!);
    if (parsed == null || parsed < 0 || parsed >= optionCount) {
      return null;
    }

    return parsed;
  }
}
