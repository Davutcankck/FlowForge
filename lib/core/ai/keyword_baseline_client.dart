import 'dart:convert';

import 'llm_client.dart';

/// Koşul (A): Anahtar kelime tabanlı basit taban çizgisi (LLM kullanmaz).
///
/// SDD 14.7 karşılaştırma tablosundaki `(A)` taban çizgisini deterministik,
/// hızlı ve ücretsiz olarak üretir. `PromptBuilder` biçimindeki hem adım adım
/// soruları hem de parametre çıkarma prompt'larını işleyebilir.
class KeywordBaselineLlmClient implements LlmClient {
  const KeywordBaselineLlmClient();

  static final RegExp _userRequestRegex = RegExp(
    r'(?:Kullanıcı isteği|User request):\s*"((?:\\.|[^"\\])*)"',
  );
  static final RegExp _questionRegex = RegExp(r'(?:Soru|Question):\s*(.+)');
  static final RegExp _optionLineRegex = RegExp(r'^(\d+)\)\s*(.+)$');
  static final RegExp _urlRegex = RegExp(r'https?://[^\s,;)\]>"]+');
  static final RegExp _pathRegex =
      RegExp(r'(?:webhook|Webhook)\s+/([A-Za-z0-9_-]+)');
  static final RegExp _methodRegex =
      RegExp(r'\b(GET|POST|PUT|PATCH|DELETE|HEAD|OPTIONS)\b', caseSensitive: false);

  @override
  Future<String> complete(String prompt, {int maxTokens = 64}) async {
    final reqMatch = _userRequestRegex.firstMatch(prompt);
    final rawRequest = reqMatch == null
        ? prompt
        : reqMatch.group(1)!.replaceAll(r'\"', '"').replaceAll(r'\\', r'\');
    final lowerReq = rawRequest.toLowerCase();

    // Parametre çıkarma prompt'u mu?
    if (prompt.contains('Allowed JSON keys:') ||
        prompt.contains('İzinli JSON anahtarları:')) {
      final result = <String, String>{};
      if (prompt.contains('httpRequest')) {
        final urlMatch = _urlRegex.firstMatch(rawRequest);
        if (urlMatch != null) {
          var url = urlMatch.group(0)!;
          while (url.endsWith('.') || url.endsWith(',')) {
            url = url.substring(0, url.length - 1);
          }
          result['url'] = url;
        }
        final methodMatch = _methodRegex.firstMatch(rawRequest);
        if (methodMatch != null) {
          result['method'] = methodMatch.group(1)!.toUpperCase();
        }
      } else if (prompt.contains('webhook')) {
        final pathMatch = _pathRegex.firstMatch(rawRequest);
        if (pathMatch != null) {
          result['path'] = pathMatch.group(1)!;
        }
      }
      return jsonEncode(result);
    }

    // Seçenek satırlarını ayrıştır
    final options = <int, String>{};
    for (final line in prompt.split('\n')) {
      final m = _optionLineRegex.firstMatch(line.trim());
      if (m != null) {
        final idx = int.tryParse(m.group(1)!);
        if (idx != null) {
          options[idx] = m.group(2)!.trim().toLowerCase();
        }
      }
    }
    if (options.isEmpty) return '0';

    final qText =
        (_questionRegex.firstMatch(prompt)?.group(1) ?? '').toLowerCase();

    // 1. Tetikleyici sorusu
    if (qText.contains('tetik') || qText.contains('trigger')) {
      if (lowerReq.contains('webhook')) return _pickMatching(options, ['webhook']);
      if (lowerReq.contains('zamanlay') ||
          lowerReq.contains('schedule') ||
          lowerReq.contains('her sabah') ||
          lowerReq.contains('her saat') ||
          lowerReq.contains('every ')) {
        return _pickMatching(options, ['zamanlay', 'schedule']);
      }
      if (lowerReq.contains('telegram')) {
        return _pickMatching(options, ['telegram']);
      }
      return '0';
    }

    // 2. Koşul (IF) sorusu
    if (qText.contains('koşul') || qText.contains('condition')) {
      final hasNegatedIf = lowerReq.contains('koşul yok') ||
          lowerReq.contains('koşul koyma') ||
          lowerReq.contains('no condition') ||
          lowerReq.contains('do not add an if');
      if (!hasNegatedIf &&
          (lowerReq.contains('koşul') ||
              lowerReq.contains('condition') ||
              lowerReq.contains('doğruysa') ||
              lowerReq.contains('if true') ||
              lowerReq.contains(' if '))) {
        return _pickMatching(options, ['evet', 'yes', 'koşul', 'if']);
      }
      return _pickMatching(options, ['hayır', 'no', 'yok', 'none']);
    }

    // 3. Dal devam sorusu (q_branch_continue)
    if (qText.contains('başka bir adım') ||
        qText.contains('devam') ||
        qText.contains('sonra') ||
        qText.contains('another step') ||
        qText.contains('continue')) {
      return _pickMatching(options, ['bitir', 'finish', 'end', 'done']);
    }

    // 4. Aksiyon / çıktı / dal sorusu: metindeki son/uygun servis anahtar sözcüğü
    final serviceKeywords = <String, List<String>>{
      'http': ['http', 'api', 'istek', 'request', 'post ', 'get ', 'put ', 'patch ', 'delete '],
      'sheets': ['sheets', 'tablo', 'spreadsheet'],
      'telegram': ['telegram'],
      'gmail': ['gmail', 'e-posta', 'email', 'mail'],
      'set': ['set ', 'biçimlendir', 'format', 'normalize'],
      'respond': ['webhook yanıt', 'respond to webhook', 'respondtowebhook'],
    };

    // Çıktı / dal sorusunda mümkünse sondaki hedef servisi, aksiyonda baştakini seç
    final isOutputQuestion = qText.contains('nereye') ||
        qText.contains('çıktı') ||
        qText.contains('output') ||
        qText.contains('where should') ||
        qText.contains('doğruysa') ||
        qText.contains('yanlışsa') ||
        qText.contains('true') ||
        qText.contains('false');

    if (isOutputQuestion) {
      int bestPos = -1;
      String? bestService;
      for (final entry in serviceKeywords.entries) {
        for (final kw in entry.value) {
          final pos = lowerReq.lastIndexOf(kw);
          if (pos > bestPos) {
            bestPos = pos;
            bestService = entry.key;
          }
        }
      }
      if (bestService != null) {
        final picked = _pickByService(options, bestService);
        if (picked != null) return picked;
      }
    } else {
      int bestPos = 1 << 30;
      String? bestService;
      for (final entry in serviceKeywords.entries) {
        for (final kw in entry.value) {
          final pos = lowerReq.indexOf(kw);
          if (pos != -1 && pos < bestPos) {
            bestPos = pos;
            bestService = entry.key;
          }
        }
      }
      if (bestService != null) {
        final picked = _pickByService(options, bestService);
        if (picked != null) return picked;
      }
    }

    return _pickMatching(options, ['hiçbir', 'yok', 'skip', 'none', 'bitir', 'end']);
  }

  String _pickMatching(Map<int, String> options, List<String> needles) {
    for (final entry in options.entries) {
      for (final needle in needles) {
        if (entry.value.contains(needle)) {
          return '${entry.key}';
        }
      }
    }
    return '${options.keys.first}';
  }

  String? _pickByService(Map<int, String> options, String service) {
    final labels = switch (service) {
      'http' => ['http'],
      'sheets' => ['sheets', 'google sheets'],
      'telegram' => ['telegram'],
      'gmail' => ['gmail'],
      'set' => ['set', 'veri'],
      'respond' => ['yanıt', 'respond'],
      _ => const <String>[],
    };
    for (final entry in options.entries) {
      for (final label in labels) {
        if (entry.value.contains(label)) {
          return '${entry.key}';
        }
      }
    }
    return null;
  }
}
