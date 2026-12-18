import 'package:flutter/foundation.dart';

import '../l10n/app_strings.dart';

/// Veri kümesi alt kümesi: geliştirme (`dev`, 30) veya test (`test`, 70).
enum EvalSplit { dev, test }

/// SDD 14.7 karşılaştırma koşulları.
enum EvalCondition {
  /// (A) Anahtar kelime tabanlı basit taban çizgisi (LLM yok).
  keywordBaseline('A_keyword_baseline'),

  /// (B) Yerel model adım adım mod (parametre çıkarma ve onarım kapalı).
  localStepByStep('B_local_step'),

  /// (C) Yerel model adım adım + parametre çıkarma + onarım turu.
  localStepByStepWithRepair('C_local_step_repair'),

  /// (D) Yerel model tek seferde plan modu.
  localOneShot('D_local_oneshot');

  const EvalCondition(this.csvName);
  final String csvName;

  static EvalCondition? fromCsvName(String name) {
    for (final c in EvalCondition.values) {
      if (c.csvName == name) return c;
    }
    return null;
  }
}

/// Zor örnekler (`Z4`, `Z5`) için beklenen güvenli davranış sözleşmesi.
enum HardCaseExpectation {
  none,
  fallbackOrSafePartial,
  fallbackOrSafeDefault,
}

/// Tek bir doğal dil değerlendirme örneği.
@immutable
class EvalCase {
  const EvalCase({
    required this.id,
    required this.split,
    required this.lang,
    required this.category,
    required this.prompt,
    this.expectedAnswers,
    this.expectedParams = const {},
    this.forbiddenTemplateKeys = const [],
    this.hardExpectation = HardCaseExpectation.none,
  });

  final String id;
  final EvalSplit split;
  final AppLang lang;
  final String category;
  final String prompt;

  /// `Z4` (katalog dışı) ve `Z5` (belirsiz) örneklerde `null`.
  final List<String>? expectedAnswers;

  /// Düğüm şablon anahtarı -> beklenen parametre anahtar/değerleri.
  final Map<String, Map<String, dynamic>> expectedParams;

  /// `Z2` olumsuzlama örneklerinde modelde bulunmaması gereken düğümler.
  final List<String> forbiddenTemplateKeys;

  final HardCaseExpectation hardExpectation;
}

/// Ölçüm koşusunun cihaz ve model üstverisi (tekrarlanabilirlik için).
@immutable
class EvalDeviceInfo {
  const EvalDeviceInfo({
    required this.deviceModel,
    required this.androidSdk,
    required this.abi,
    required this.modelId,
    required this.modelBytes,
    required this.modelSha256,
    this.temperature = 0.0,
  });

  final String deviceModel;
  final int androidSdk;
  final String abi;
  final String modelId;
  final int modelBytes;
  final String modelSha256;
  final double temperature;
}

/// Tek bir `(koşul, istek, tekrar)` koşusunun CSV satırı.
@immutable
class EvalRunRow {
  const EvalRunRow({
    required this.runTimestampUtc,
    required this.deviceModel,
    required this.androidSdk,
    required this.abi,
    required this.modelId,
    required this.modelBytes,
    required this.modelSha256,
    required this.temperature,
    required this.condition,
    required this.split,
    required this.caseId,
    required this.lang,
    required this.category,
    required this.repeatIndex,
    required this.plannerStatus,
    required this.validFlow,
    required this.exactMatch,
    required this.hardCaseSafe,
    required this.paramMatch,
    required this.groundingDroppedCount,
    required this.llmCalls,
    required this.retries,
    required this.repairs,
    required this.fellBackToStep,
    required this.latencyMs,
    required this.producedNodes,
    required this.producedEdges,
  });

  final String runTimestampUtc;
  final String deviceModel;
  final int androidSdk;
  final String abi;
  final String modelId;
  final int modelBytes;
  final String modelSha256;
  final double temperature;
  final String condition;
  final String split;
  final String caseId;
  final String lang;
  final String category;
  final int repeatIndex;
  final String plannerStatus;
  final bool validFlow;
  final bool? exactMatch;
  final bool? hardCaseSafe;
  final bool? paramMatch;
  final int groundingDroppedCount;
  final int llmCalls;
  final int retries;
  final int repairs;
  final bool fellBackToStep;
  final int latencyMs;
  final String producedNodes;
  final String producedEdges;

  static const List<String> csvHeaders = <String>[
    'run_timestamp_utc',
    'device_model',
    'android_sdk',
    'abi',
    'model_id',
    'model_bytes',
    'model_sha256',
    'temperature',
    'condition',
    'split',
    'case_id',
    'lang',
    'category',
    'repeat_index',
    'planner_status',
    'valid_flow',
    'exact_match',
    'hard_case_safe',
    'param_match',
    'grounding_dropped_count',
    'llm_calls',
    'retries',
    'repairs',
    'fell_back_to_step',
    'latency_ms',
    'produced_nodes',
    'produced_edges',
  ];

  static String escapeCsv(String value) {
    if (value.contains(',') ||
        value.contains('"') ||
        value.contains('\n') ||
        value.contains('\r')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  String toCsvRow() {
    final fields = <String>[
      runTimestampUtc,
      deviceModel,
      '$androidSdk',
      abi,
      modelId,
      '$modelBytes',
      modelSha256,
      temperature.toStringAsFixed(1),
      condition,
      split,
      caseId,
      lang,
      category,
      '$repeatIndex',
      plannerStatus,
      '$validFlow',
      exactMatch == null ? '' : '$exactMatch',
      hardCaseSafe == null ? '' : '$hardCaseSafe',
      paramMatch == null ? '' : '$paramMatch',
      '$groundingDroppedCount',
      '$llmCalls',
      '$retries',
      '$repairs',
      '$fellBackToStep',
      '$latencyMs',
      producedNodes,
      producedEdges,
    ];
    return fields.map(escapeCsv).join(',');
  }
}

/// Tek bir koşul için özetlenmiş SDD 14.7 metrikleri.
@immutable
class EvalSummary {
  const EvalSummary({
    required this.condition,
    required this.totalRuns,
    required this.validFlowRate,
    required this.exactMatchRate,
    required this.hardCaseSafeRate,
    required this.paramAccuracy,
    required this.totalGroundingDropped,
    required this.avgLlmCalls,
    required this.avgRepairs,
    required this.consistencyRate,
    required this.latencyMsP50,
    required this.latencyMsP95,
    required this.latencyMsMean,
  });

  final String condition;
  final int totalRuns;
  final double validFlowRate;
  final double exactMatchRate;
  final double hardCaseSafeRate;
  final double paramAccuracy;
  final int totalGroundingDropped;
  final double avgLlmCalls;
  final double avgRepairs;
  final double consistencyRate;
  final double latencyMsP50;
  final double latencyMsP95;
  final double latencyMsMean;
}
