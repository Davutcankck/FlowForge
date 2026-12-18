import '../export/validator.dart';
import '../l10n/app_strings.dart';

/// SDD 14.3 & 14.4 kurallarına uygun adım adım, tek seferlik, parametre çıkarma
/// ve onarım prompt oluşturucu.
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

  /// Eklenen düğüm için izinli parametre anahtarlarını isteyen prompt üretir (FR-15).
  /// `strictRetry: true` olduğunda (`V-04` yeniden çıkarma turu) eksik zorunlu
  /// anahtarı açıkça metinden birebir çıkarmasını ister.
  String buildParamExtractionPrompt({
    required String userRequest,
    required String templateKey,
    required List<String> allowedKeys,
    AppLang lang = AppLang.tr,
    bool strictRetry = false,
  }) {
    final safeRequest = sanitizeUserRequest(userRequest);
    final keysLabel = allowedKeys.join(', ');

    if (lang == AppLang.en) {
      final buffer = StringBuffer()
        ..writeln('User request: "$safeRequest"')
        ..writeln('Node template: $templateKey')
        ..writeln('Allowed JSON keys: $keysLabel');
      if (strictRetry) {
        buffer.writeln(
          'STRICT RETRY (V-04): Required parameter is missing. Extract only the exact value explicitly written in the user request; never invent values.',
        );
      }
      buffer.write(
        'Return only a JSON object with those keys. If a value is not explicitly present in the user request, omit it or return {}.',
      );
      return buffer.toString();
    }

    final buffer = StringBuffer()
      ..writeln('Kullanıcı isteği: "$safeRequest"')
      ..writeln('Düğüm şablonu: $templateKey')
      ..writeln('İzinli JSON anahtarları: $keysLabel');
    if (strictRetry) {
      buffer.writeln(
        'SIKI YENİDEN ÇIKARMA (V-04): Zorunlu parametre boş kaldı. Yalnızca kullanıcı isteğinde birebir yazan değeri çıkar; asla değer uydurma.',
      );
    }
    buffer.write(
      'Yalnızca bu anahtarları içeren tek bir JSON nesnesi döndür. Bulamazsan boş bırak ({} döndür).',
    );
    return buffer.toString();
  }

  /// Tek seferde `labelKey` dizisi isteyen prompt üretir (SDD 14.3).
  String buildOneShotPrompt({
    required String userRequest,
    required List<String> validLabelKeys,
    AppLang lang = AppLang.tr,
  }) {
    final safeRequest = sanitizeUserRequest(userRequest);
    final catalogList = validLabelKeys.join(', ');

    if (lang == AppLang.en) {
      return 'User request: "$safeRequest"\n'
          'Allowed option keys: [$catalogList]\n'
          'Return only a JSON array of option keys in order (for example ["trigger.webhook", "action.httpRequest", "cond.none", "out.telegram", "branch.end"]).';
    }

    return 'Kullanıcı isteği: "$safeRequest"\n'
        'Geçerli seçenek anahtarları: [$catalogList]\n'
        'Soru ağacı sırasıyla yalnızca seçenek anahtarlarından oluşan bir JSON dizisi yaz '
        '(örnek: ["trigger.webhook", "action.httpRequest", "cond.none", "out.telegram", "branch.end"]).';
  }

  /// Savunma amaçlı doğrulama hatası onarım turu için adım adım prompt üretir (FR-16).
  String buildRepairStepPrompt({
    required String userRequest,
    required List<String> selectedLabels,
    required String questionText,
    required List<String> optionLabels,
    required List<ValidationIssue> errors,
    required String previousFlowSummary,
    AppLang lang = AppLang.tr,
  }) {
    final errorSummary = [
      for (final err in errors) '[${err.code}] ${err.message}',
    ].join('; ');

    final stepBody = buildStepPrompt(
      userRequest: userRequest,
      selectedLabels: selectedLabels,
      questionText: questionText,
      optionLabels: optionLabels,
      lang: lang,
    );

    if (lang == AppLang.en) {
      return 'Validation errors to fix: $errorSummary\n'
          'Previous flow summary: $previousFlowSummary\n'
          '$stepBody';
    }

    return 'Düzeltilecek doğrulama hataları: $errorSummary\n'
        'Önceki akış özeti: $previousFlowSummary\n'
        '$stepBody';
  }
}
