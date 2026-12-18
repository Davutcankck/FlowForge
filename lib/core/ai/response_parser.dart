import 'dart:convert';

/// Modelin ham metin cevabından geçerli seçenek indeksini ve tek seferlik
/// `labelKey` dizisini ayıklar (SDD 14.3 & NFR-08).
class ResponseParser {
  const ResponseParser();

  static final RegExp _firstIntPattern = RegExp(r'-?\d+');
  static final RegExp _fencedBlockPattern =
      RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false);
  static final RegExp _labelKeyTokenPattern =
      RegExp(r'\b(?:trigger|action|cond|out|branch)\.[A-Za-z][A-Za-z0-9_]*\b');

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

  /// Tek seferde plan modunda model çıktısından `labelKey` aday dizisini ayıklar.
  /// Bozuk veya boş çıktıda `const []` döner (asla istisna fırlatmaz).
  List<String> parseOneShotKeys(String rawResponse) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) return const <String>[];

    // 1. Doğrudan JSON dizisi
    final direct = _tryDecodeStringList(trimmed);
    if (direct != null) return direct;

    // 2. Markdown ```json ... ``` kod bloğu
    final fenced = _fencedBlockPattern.firstMatch(trimmed);
    if (fenced != null) {
      final fromFence = _tryDecodeStringList(fenced.group(1)!.trim());
      if (fromFence != null) return fromFence;
    }

    // 3. Metin içindeki ilk [ ... ] JSON dizisi
    final openBracket = trimmed.indexOf('[');
    final closeBracket = trimmed.lastIndexOf(']');
    if (openBracket != -1 && closeBracket > openBracket) {
      final slice = trimmed.substring(openBracket, closeBracket + 1);
      final fromSlice = _tryDecodeStringList(slice);
      if (fromSlice != null) return fromSlice;
    }

    // 4. Yedek: metin içindeki `kategori.anahtar` biçimli belirteçler
    final matches = _labelKeyTokenPattern
        .allMatches(trimmed)
        .map((m) => m.group(0)!)
        .toList();
    if (matches.isEmpty) return const <String>[];
    return List<String>.unmodifiable(matches);
  }

  List<String>? _tryDecodeStringList(String candidate) {
    try {
      final decoded = jsonDecode(candidate);
      if (decoded is List) {
        final keys = <String>[
          for (final item in decoded)
            if (item is String && item.trim().isNotEmpty) item.trim(),
        ];
        return List<String>.unmodifiable(keys);
      }
    } catch (_) {}
    return null;
  }
}
