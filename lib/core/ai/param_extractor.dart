import 'dart:convert';

import '../catalog/node_catalog.dart';
import '../l10n/app_strings.dart';
import 'llm_client.dart';
import 'prompt_builder.dart';

/// Katalog şablonunun `paramKeys` alanına göre doğal dil isteğinden doğrulanmış
/// ve grounded parametre sözlüğü çıkaran saf Dart bileşeni (FR-15, SDD 14.3).
class ParamExtractor {
  const ParamExtractor({
    this.promptBuilder = const PromptBuilder(),
    this.lang = AppLang.tr,
  });

  final PromptBuilder promptBuilder;
  final AppLang lang;

  /// Kabul edilen en yüksek URL karakter uzunluğu (Faz 9 Madde c).
  static const int maxUrlLength = 2048;

  static const Set<String> _allowedHttpMethods = <String>{
    'GET',
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'HEAD',
    'OPTIONS',
  };

  static final RegExp _multiWhitespace = RegExp(r'\s+');
  static final RegExp _anyWhitespace = RegExp(r'\s');
  static final RegExp _whitespaceOrControl = RegExp(r'[\s\x00-\x1F\x7F]');
  static final RegExp _fencedJsonBlock =
      RegExp(r'```(?:json)?\s*([\s\S]*?)```', caseSensitive: false);

  /// Katalogdaki şablonun `paramKeys` listesinden izinli anahtarları döndürür.
  /// Koda gömülü şablon->anahtar tablosu tutmaz (NFR-05, Faz 9 Madde d).
  List<String> allowedKeysForTemplate(String templateKey) {
    final template = NodeCatalog.byKey(templateKey);
    if (template == null || template.paramKeys.isEmpty) {
      return const <String>[];
    }
    return List<String>.unmodifiable(template.paramKeys);
  }

  /// Ham model çıktısından izinli, güvenli ve grounded parametreleri ve
  /// grounding aşamasında elenen anahtarların raporunu döndürür (Faz 10 c).
  ({Map<String, dynamic> params, List<String> droppedByGroundingKeys})
      extractWithReport({
    required String rawResponse,
    required String templateKey,
    required String userRequest,
    Iterable<String>? restrictToKeys,
  }) {
    final templateKeys = allowedKeysForTemplate(templateKey);
    if (templateKeys.isEmpty) {
      return (
        params: const <String, dynamic>{},
        droppedByGroundingKeys: const <String>[],
      );
    }

    final allowedSet = templateKeys.toSet();
    if (restrictToKeys != null) {
      allowedSet.retainAll(restrictToKeys.toSet());
    }
    if (allowedSet.isEmpty) {
      return (
        params: const <String, dynamic>{},
        droppedByGroundingKeys: const <String>[],
      );
    }

    final decodedMap = _tryParseJsonObject(rawResponse);
    if (decodedMap == null || decodedMap.isEmpty) {
      return (
        params: const <String, dynamic>{},
        droppedByGroundingKeys: const <String>[],
      );
    }

    final normalizedRequest = _normalizeForGrounding(userRequest);
    final sanitized = <String, dynamic>{};
    final droppedByGrounding = <String>[];

    for (final entry in decodedMap.entries) {
      final key = entry.key;
      if (!allowedSet.contains(key)) {
        continue;
      }

      final rawValue = entry.value;
      if (rawValue is! String) {
        continue;
      }

      if (key == 'url') {
        final result = _validateAndGroundUrl(rawValue, normalizedRequest);
        if (result.value != null) {
          sanitized['url'] = result.value;
        } else if (result.droppedByGrounding) {
          droppedByGrounding.add('url');
        }
      } else if (key == 'method') {
        final validMethod = _validateHttpMethod(rawValue);
        if (validMethod != null) {
          sanitized['method'] = validMethod;
        }
      } else if (key == 'path') {
        final result = _validateAndGroundPath(rawValue, normalizedRequest);
        if (result.value != null) {
          sanitized['path'] = result.value;
        } else if (result.droppedByGrounding) {
          droppedByGrounding.add('path');
        }
      } else {
        final result =
            _validateAndGroundGenericString(rawValue, normalizedRequest);
        if (result.value != null) {
          sanitized[key] = result.value;
        } else if (result.droppedByGrounding) {
          droppedByGrounding.add(key);
        }
      }
    }

    return (
      params: Map<String, dynamic>.unmodifiable(sanitized),
      droppedByGroundingKeys: List<String>.unmodifiable(droppedByGrounding),
    );
  }

  /// Ham model çıktısından izinli, güvenli ve grounded parametreleri ayıklar.
  /// Bozuk çıktıda asla istisna fırlatmaz; geçerli alan yoksa `{}` döner.
  Map<String, dynamic> extractFromRaw({
    required String rawResponse,
    required String templateKey,
    required String userRequest,
    Iterable<String>? restrictToKeys,
  }) {
    return extractWithReport(
      rawResponse: rawResponse,
      templateKey: templateKey,
      userRequest: userRequest,
      restrictToKeys: restrictToKeys,
    ).params;
  }

  /// Şablonun izinli anahtarı varsa [client] üzerinden parametre çıkarımı yapar
  /// ve grounding elenme raporunu da döndürür (Faz 10 c).
  Future<
      ({
        Map<String, dynamic> params,
        bool calledLlm,
        List<String> droppedByGroundingKeys,
      })> extractForTemplateWithReport({
    required LlmClient client,
    required String templateKey,
    required String userRequest,
    AppLang? lang,
    bool strictRetry = false,
    Iterable<String>? restrictToKeys,
  }) async {
    final templateKeys = allowedKeysForTemplate(templateKey);
    final effectiveKeys = restrictToKeys == null
        ? templateKeys
        : [
            for (final k in templateKeys)
              if (restrictToKeys.contains(k)) k,
          ];

    if (effectiveKeys.isEmpty) {
      return (
        params: const <String, dynamic>{},
        calledLlm: false,
        droppedByGroundingKeys: const <String>[],
      );
    }

    final prompt = promptBuilder.buildParamExtractionPrompt(
      userRequest: userRequest,
      templateKey: templateKey,
      allowedKeys: effectiveKeys,
      lang: lang ?? this.lang,
      strictRetry: strictRetry,
    );

    try {
      final raw = await client.complete(prompt, maxTokens: 96);
      final report = extractWithReport(
        rawResponse: raw,
        templateKey: templateKey,
        userRequest: userRequest,
        restrictToKeys: effectiveKeys,
      );
      return (
        params: report.params,
        calledLlm: true,
        droppedByGroundingKeys: report.droppedByGroundingKeys,
      );
    } catch (_) {
      return (
        params: const <String, dynamic>{},
        calledLlm: true,
        droppedByGroundingKeys: const <String>[],
      );
    }
  }

  /// Şablonun izinli anahtarı varsa [client] üzerinden parametre çıkarımı yapar.
  /// `LlmClient` hata veya zaman aşımı fırlatırsa çökmez ve boş sözlük döner (FR-15).
  Future<({Map<String, dynamic> params, bool calledLlm})> extractForTemplate({
    required LlmClient client,
    required String templateKey,
    required String userRequest,
    AppLang? lang,
    bool strictRetry = false,
    Iterable<String>? restrictToKeys,
  }) async {
    final report = await extractForTemplateWithReport(
      client: client,
      templateKey: templateKey,
      userRequest: userRequest,
      lang: lang,
      strictRetry: strictRetry,
      restrictToKeys: restrictToKeys,
    );
    return (params: report.params, calledLlm: report.calledLlm);
  }

  String _normalizeForGrounding(String text) {
    return text.trim().replaceAll(_multiWhitespace, ' ').toLowerCase();
  }

  bool _isGroundedInRequest(String candidate, String normalizedRequest) {
    if (normalizedRequest.isEmpty) return false;
    final normalizedCandidate = _normalizeForGrounding(candidate);
    if (normalizedCandidate.isEmpty) return false;
    return normalizedRequest.contains(normalizedCandidate);
  }

  ({String? value, bool droppedByGrounding}) _validateAndGroundUrl(
    String rawUrl,
    String normalizedRequest,
  ) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.length > maxUrlLength) {
      return (value: null, droppedByGrounding: false);
    }
    if (_anyWhitespace.hasMatch(trimmed)) {
      return (value: null, droppedByGrounding: false);
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      return (value: null, droppedByGrounding: false);
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return (value: null, droppedByGrounding: false);
    }
    if (!uri.hasAuthority || uri.host.isEmpty) {
      return (value: null, droppedByGrounding: false);
    }

    // Kullanıcı bilgisi (user:pass@ veya user@) içeren URL'leri reddet (Faz 9 Madde c)
    if (uri.userInfo.isNotEmpty || _authorityHasAtSign(trimmed)) {
      return (value: null, droppedByGrounding: false);
    }

    // Grounding: kullanıcı isteğinde birebir geçmeyen uydurma URL atılır (Faz 9 Madde b)
    if (!_isGroundedInRequest(trimmed, normalizedRequest)) {
      return (value: null, droppedByGrounding: true);
    }

    return (value: trimmed, droppedByGrounding: false);
  }

  bool _authorityHasAtSign(String url) {
    final schemeSep = url.indexOf('://');
    if (schemeSep == -1) return false;
    final rest = url.substring(schemeSep + 3);
    var end = rest.length;
    for (final sep in const ['/', '?', '#']) {
      final idx = rest.indexOf(sep);
      if (idx != -1 && idx < end) {
        end = idx;
      }
    }
    final authority = rest.substring(0, end);
    return authority.contains('@');
  }

  String? _validateHttpMethod(String rawMethod) {
    final upper = rawMethod.trim().toUpperCase();
    if (!_allowedHttpMethods.contains(upper)) {
      return null;
    }
    return upper;
  }

  ({String? value, bool droppedByGrounding}) _validateAndGroundPath(
    String rawPath,
    String normalizedRequest,
  ) {
    var clean = rawPath.trim();
    while (clean.startsWith('/')) {
      clean = clean.substring(1).trim();
    }
    if (clean.isEmpty || clean.length > 512) {
      return (value: null, droppedByGrounding: false);
    }
    if (_whitespaceOrControl.hasMatch(clean) || clean.contains('://')) {
      return (value: null, droppedByGrounding: false);
    }

    // Grounding: kullanıcı isteğinde birebir geçmeyen path atılır (Faz 9 Madde b)
    if (!_isGroundedInRequest(clean, normalizedRequest)) {
      return (value: null, droppedByGrounding: true);
    }

    return (value: clean, droppedByGrounding: false);
  }

  ({String? value, bool droppedByGrounding}) _validateAndGroundGenericString(
    String rawVal,
    String normalizedRequest,
  ) {
    final trimmed = rawVal.trim();
    if (trimmed.isEmpty || trimmed.length > 512) {
      return (value: null, droppedByGrounding: false);
    }
    if (!_isGroundedInRequest(trimmed, normalizedRequest)) {
      return (value: null, droppedByGrounding: true);
    }
    return (value: trimmed, droppedByGrounding: false);
  }

  Map<String, dynamic>? _tryParseJsonObject(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // 1. Doğrudan JSON ayrıştırma
    final direct = _decodeAsMap(trimmed);
    if (direct != null) return direct;

    // 2. Markdown ```json ... ``` kod bloğu
    final fenced = _fencedJsonBlock.firstMatch(trimmed);
    if (fenced != null) {
      final inside = _decodeAsMap(fenced.group(1)!.trim());
      if (inside != null) return inside;
    }

    // 3. Metin içindeki ilk dengeli { ... } JSON nesnesi
    final firstBrace = trimmed.indexOf('{');
    if (firstBrace == -1) return null;

    var depth = 0;
    var inString = false;
    var escaped = false;

    for (var i = firstBrace; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (escaped) {
        escaped = false;
        continue;
      }
      if (ch == r'\' && inString) {
        escaped = true;
        continue;
      }
      if (ch == '"') {
        inString = !inString;
        continue;
      }
      if (inString) continue;

      if (ch == '{') {
        depth++;
      } else if (ch == '}') {
        depth--;
        if (depth == 0) {
          final candidate = trimmed.substring(firstBrace, i + 1);
          return _decodeAsMap(candidate);
        }
      }
    }

    return null;
  }

  Map<String, dynamic>? _decodeAsMap(String candidate) {
    try {
      final decoded = jsonDecode(candidate);
      if (decoded is Map) {
        return <String, dynamic>{
          for (final entry in decoded.entries)
            if (entry.key is String) entry.key as String: entry.value,
        };
      }
    } catch (_) {}
    return null;
  }
}
