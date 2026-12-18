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

  /// Ham model çıktısından izinli, güvenli ve grounded parametreleri ayıklar.
  /// Bozuk çıktıda asla istisna fırlatmaz; geçerli alan yoksa `{}` döner.
  Map<String, dynamic> extractFromRaw({
    required String rawResponse,
    required String templateKey,
    required String userRequest,
    Iterable<String>? restrictToKeys,
  }) {
    final templateKeys = allowedKeysForTemplate(templateKey);
    if (templateKeys.isEmpty) {
      return const <String, dynamic>{};
    }

    final allowedSet = templateKeys.toSet();
    if (restrictToKeys != null) {
      allowedSet.retainAll(restrictToKeys.toSet());
    }
    if (allowedSet.isEmpty) {
      return const <String, dynamic>{};
    }

    final decodedMap = _tryParseJsonObject(rawResponse);
    if (decodedMap == null || decodedMap.isEmpty) {
      return const <String, dynamic>{};
    }

    final normalizedRequest = _normalizeForGrounding(userRequest);
    final sanitized = <String, dynamic>{};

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
        final validUrl = _validateAndGroundUrl(rawValue, normalizedRequest);
        if (validUrl != null) {
          sanitized['url'] = validUrl;
        }
      } else if (key == 'method') {
        final validMethod = _validateHttpMethod(rawValue);
        if (validMethod != null) {
          sanitized['method'] = validMethod;
        }
      } else if (key == 'path') {
        final validPath = _validateAndGroundPath(rawValue, normalizedRequest);
        if (validPath != null) {
          sanitized['path'] = validPath;
        }
      } else {
        final validGeneric =
            _validateAndGroundGenericString(rawValue, normalizedRequest);
        if (validGeneric != null) {
          sanitized[key] = validGeneric;
        }
      }
    }

    return Map<String, dynamic>.unmodifiable(sanitized);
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
    final templateKeys = allowedKeysForTemplate(templateKey);
    final effectiveKeys = restrictToKeys == null
        ? templateKeys
        : [
            for (final k in templateKeys)
              if (restrictToKeys.contains(k)) k,
          ];

    if (effectiveKeys.isEmpty) {
      return (params: const <String, dynamic>{}, calledLlm: false);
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
      final extracted = extractFromRaw(
        rawResponse: raw,
        templateKey: templateKey,
        userRequest: userRequest,
        restrictToKeys: effectiveKeys,
      );
      return (params: extracted, calledLlm: true);
    } catch (_) {
      return (params: const <String, dynamic>{}, calledLlm: true);
    }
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

  String? _validateAndGroundUrl(String rawUrl, String normalizedRequest) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.length > maxUrlLength) {
      return null;
    }
    if (_anyWhitespace.hasMatch(trimmed)) {
      return null;
    }

    final uri = Uri.tryParse(trimmed);
    if (uri == null) {
      return null;
    }

    final scheme = uri.scheme.toLowerCase();
    if (scheme != 'http' && scheme != 'https') {
      return null;
    }
    if (!uri.hasAuthority || uri.host.isEmpty) {
      return null;
    }

    // Kullanıcı bilgisi (user:pass@ veya user@) içeren URL'leri reddet (Faz 9 Madde c)
    if (uri.userInfo.isNotEmpty || _authorityHasAtSign(trimmed)) {
      return null;
    }

    // Grounding: kullanıcı isteğinde birebir geçmeyen uydurma URL atılır (Faz 9 Madde b)
    if (!_isGroundedInRequest(trimmed, normalizedRequest)) {
      return null;
    }

    return trimmed;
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

  String? _validateAndGroundPath(String rawPath, String normalizedRequest) {
    var clean = rawPath.trim();
    while (clean.startsWith('/')) {
      clean = clean.substring(1).trim();
    }
    if (clean.isEmpty || clean.length > 512) {
      return null;
    }
    if (_whitespaceOrControl.hasMatch(clean) || clean.contains('://')) {
      return null;
    }

    // Grounding: kullanıcı isteğinde birebir geçmeyen path atılır (Faz 9 Madde b)
    if (!_isGroundedInRequest(clean, normalizedRequest)) {
      return null;
    }

    return clean;
  }

  String? _validateAndGroundGenericString(
    String rawVal,
    String normalizedRequest,
  ) {
    final trimmed = rawVal.trim();
    if (trimmed.isEmpty || trimmed.length > 512) {
      return null;
    }
    if (!_isGroundedInRequest(trimmed, normalizedRequest)) {
      return null;
    }
    return trimmed;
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
