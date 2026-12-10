import '../l10n/app_strings.dart';

/// SDD 14.3 & 14.4 kurallarına uygun adım adım prompt oluşturucu.
class PromptBuilder {
  const PromptBuilder();

  static final RegExp _whitespaceOrNewline = RegExp(r'[\r\n\t]+|\s{2,}');

  /// Kullanıcı metnini prompt injection'a karşı tek satırlı ve tırnak-güvenli
  /// veri dizgesine dönüştürür (SDD 14.4).
  String sanitizeUserRequest(String rawRequest) {
    final singleLine = rawRequest.replaceAll(_whitespaceOrNewline, ' ').trim();
    return singleLine.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  }

  /// Adım adım seçim modu için numaralı seçenek listesi içeren prompt üretir (SDD 14.3).
  String buildStepPrompt({
    required String userRequest,
    required List<String> selectedLabels,
    required String questionText,
    required List<String> optionLabels,
    AppLang lang = AppLang.tr,
  }) {
    final safeRequest = sanitizeUserRequest(userRequest);
    final buffer = StringBuffer();

    if (lang == AppLang.en) {
      final summary =
          selectedLabels.isEmpty ? 'None' : selectedLabels.join(' -> ');
      buffer
        ..writeln('User request: "$safeRequest"')
        ..writeln('Selected so far: $summary')
        ..writeln('Question: $questionText')
        ..writeln('Options:');
      for (var i = 0; i < optionLabels.length; i++) {
        buffer.writeln('$i) ${optionLabels[i]}');
      }
      buffer.write('Write only the number of one option.');
      return buffer.toString();
    }

    final summary =
        selectedLabels.isEmpty ? 'Yok' : selectedLabels.join(' -> ');
    buffer
      ..writeln('Kullanıcı isteği: "$safeRequest"')
      ..writeln('Şu ana kadar seçilenler: $summary')
      ..writeln('Soru: $questionText')
      ..writeln('Seçenekler:');
    for (var i = 0; i < optionLabels.length; i++) {
      buffer.writeln('$i) ${optionLabels[i]}');
    }
    buffer.write('Yalnızca bir seçeneğin numarasını yaz.');
    return buffer.toString();
  }
}
