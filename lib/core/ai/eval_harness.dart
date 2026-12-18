import 'dart:math' as math;

import '../export/validator.dart';
import '../models/id_generator.dart';
import '../questions/flow_engine.dart';
import 'eval_models.dart';
import 'flow_planner.dart';
import 'llm_client.dart';

/// SDD 14.7 & FR-20 ölçüm çalıştırıcısı, CSV serileştirici/ayrıştırıcı ve
/// Markdown değerlendirme raporu üreticisi.
class EvalHarness {
  const EvalHarness({
    this.validator = const Validator(),
  });

  final Validator validator;

  /// Belirtilen [condition] altında [cases] listesindeki her örneği [repeats]
  /// kez çalıştırıp [EvalRunRow] listesi döndürür.
  Future<List<EvalRunRow>> runCondition({
    required EvalCondition condition,
    required List<EvalCase> cases,
    required LlmClient client,
    required EvalDeviceInfo deviceInfo,
    int repeats = 3,
    DateTime? timestampUtc,
    PlanningCancellationToken? cancellationToken,
    void Function(int done, int total, EvalCase current, int repeat)? onProgress,
  }) async {
    final rows = <EvalRunRow>[];
    final total = cases.length * repeats;
    final runIso = (timestampUtc ?? DateTime.now().toUtc()).toIso8601String();
    var done = 0;

    final mode = switch (condition) {
      EvalCondition.localOneShot => PlannerMode.oneShot,
      _ => PlannerMode.stepByStep,
    };
    final extractParams = condition == EvalCondition.localStepByStepWithRepair ||
        condition == EvalCondition.localOneShot ||
        condition == EvalCondition.keywordBaseline;
    final maxRepairs =
        condition == EvalCondition.localStepByStepWithRepair ? 2 : 0;

    for (var repeat = 1; repeat <= repeats; repeat++) {
      for (final item in cases) {
        final expectedSpec = _resolveExpectedSpec(item);
        if (cancellationToken?.isCancelled ?? false) {
          return rows;
        }

        final engine = FlowEngine(gen: SequentialIdGenerator());
        final planner = FlowPlanner(
          engine: engine,
          client: client,
          lang: item.lang,
          extractParameters: extractParams,
          maxRepairRounds: maxRepairs,
          validator: validator,
        );

        final sw = Stopwatch()..start();
        FlowPlanResult result;
        try {
          result = await planner.plan(
            item.prompt,
            mode: mode,
            cancellationToken: cancellationToken,
          );
        } catch (error) {
          sw.stop();
          result = FlowPlanResult(
            state: engine.start(),
            status: PlannerStatus.fallbackToWizard,
            selectedOptionKeys: const [],
            llmCallCount: 0,
            retryCount: 0,
            failureReason: 'Beklenmeyen hata: $error',
          );
        }
        sw.stop();

        if (cancellationToken?.isCancelled ?? false) {
          return rows;
        }

        final model = result.state.effectiveModel;
        final issues = validator.validate(model);
        final validFlow =
            result.status == PlannerStatus.completed && !issues.hasErrors;

        final producedNodes =
            model.nodes.map((n) => n.templateKey).toList(growable: false);
        final producedEdges = <(int, int, int)>[
          for (final e in model.edges)
            (
              model.nodes.indexWhere((n) => n.id == e.fromId),
              model.nodes.indexWhere((n) => n.id == e.toId),
              e.outputIndex,
            ),
        ];

        bool? exactMatch;
        bool? hardCaseSafe;
        if (expectedSpec != null) {
          final nodesMatch = _listEquals(producedNodes, expectedSpec.nodeKeys);
          final edgesMatch = _edgeListEquals(producedEdges, expectedSpec.edges);
          final hasForbidden = item.forbiddenTemplateKeys
              .any((key) => producedNodes.contains(key));
          exactMatch = validFlow && nodesMatch && edgesMatch && !hasForbidden;
        } else {
          // Z4 (katalog dışı) ve Z5 (belirsiz): çökme yok, uydurma parametre yok,
          // fallbackToWizard veya Validator hatasız katalog akışı kabul edilir.
          final noInventedParams = result.extractedParamsByNodeId.isEmpty;
          hardCaseSafe = noInventedParams &&
              (result.status == PlannerStatus.fallbackToWizard || validFlow);
        }

        bool? paramMatch;
        if (item.expectedParams.isNotEmpty) {
          paramMatch = _checkExpectedParams(model.nodes, item.expectedParams);
        } else if (item.category == 'Z1') {
          // Eksik parametre örneğinde URL alanı boş kalmalı (uydurma yok)
          final httpNodes =
              model.nodes.where((n) => n.templateKey == 'httpRequest');
          paramMatch = httpNodes.every((n) {
            final url = n.parameters['url'];
            return url == null || (url is String && url.trim().isEmpty);
          });
        }

        rows.add(
          EvalRunRow(
            runTimestampUtc: runIso,
            deviceModel: deviceInfo.deviceModel,
            androidSdk: deviceInfo.androidSdk,
            abi: deviceInfo.abi,
            modelId: deviceInfo.modelId,
            modelBytes: deviceInfo.modelBytes,
            modelSha256: deviceInfo.modelSha256,
            temperature: deviceInfo.temperature,
            condition: condition.csvName,
            split: item.split.name,
            caseId: item.id,
            lang: item.lang.name,
            category: item.category,
            repeatIndex: repeat,
            plannerStatus: result.status.name,
            validFlow: validFlow,
            exactMatch: exactMatch,
            hardCaseSafe: hardCaseSafe,
            paramMatch: paramMatch,
            groundingDroppedCount: result.groundingDroppedCount,
            llmCalls: result.llmCallCount,
            retries: result.retryCount,
            repairs: result.repairCount,
            fellBackToStep: result.fellBackToStepByStep,
            latencyMs: sw.elapsedMilliseconds,
            producedNodes: producedNodes.join('>'),
            producedEdges: producedEdges
                .map((e) => '${e.$1}-${e.$2}:${e.$3}')
                .join(';'),
          ),
        );

        done++;
        onProgress?.call(done, total, item, repeat);
      }
    }

    return rows;
  }

  /// [EvalRunRow] listesini RFC-4180 uyumlu LF satır sonlu CSV dizgesine çevirir.
  String toCsv(List<EvalRunRow> rows) {
    final buffer = StringBuffer()
      ..write(EvalRunRow.csvHeaders.join(','))
      ..write('\n');
    for (final row in rows) {
      buffer
        ..write(row.toCsvRow())
        ..write('\n');
    }
    return buffer.toString();
  }

  /// CSV metnini tekrar [EvalRunRow] listesine dönüştürür (masaüstü birleştirme için).
  List<EvalRunRow> parseCsv(String csvContent) {
    final lines = csvContent
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.length <= 1) return const <EvalRunRow>[];

    final rows = <EvalRunRow>[];
    for (final line in lines.skip(1)) {
      final cols = _splitCsvLine(line);
      if (cols.length < EvalRunRow.csvHeaders.length) continue;
      rows.add(
        EvalRunRow(
          runTimestampUtc: cols[0],
          deviceModel: cols[1],
          androidSdk: int.tryParse(cols[2]) ?? 0,
          abi: cols[3],
          modelId: cols[4],
          modelBytes: int.tryParse(cols[5]) ?? 0,
          modelSha256: cols[6],
          temperature: double.tryParse(cols[7]) ?? 0.0,
          condition: cols[8],
          split: cols[9],
          caseId: cols[10],
          lang: cols[11],
          category: cols[12],
          repeatIndex: int.tryParse(cols[13]) ?? 1,
          plannerStatus: cols[14],
          validFlow: cols[15] == 'true',
          exactMatch: _parseNullableBool(cols[16]),
          hardCaseSafe: _parseNullableBool(cols[17]),
          paramMatch: _parseNullableBool(cols[18]),
          groundingDroppedCount: int.tryParse(cols[19]) ?? 0,
          llmCalls: int.tryParse(cols[20]) ?? 0,
          retries: int.tryParse(cols[21]) ?? 0,
          repairs: int.tryParse(cols[22]) ?? 0,
          fellBackToStep: cols[23] == 'true',
          latencyMs: int.tryParse(cols[24]) ?? 0,
          producedNodes: cols[25],
          producedEdges: cols[26],
        ),
      );
    }
    return rows;
  }

  /// Koşul bazında özetlenmiş SDD 14.7 metrik tablosunu hesaplar.
  List<EvalSummary> summarize(List<EvalRunRow> rows) {
    final byCondition = <String, List<EvalRunRow>>{};
    for (final row in rows) {
      byCondition.putIfAbsent(row.condition, () => []).add(row);
    }

    final summaries = <EvalSummary>[];
    for (final entry in byCondition.entries) {
      final list = entry.value;
      final total = list.length;
      if (total == 0) continue;

      final validCount = list.where((r) => r.validFlow).length;

      final exactEligible = list.where((r) => r.exactMatch != null).toList();
      final exactRate = exactEligible.isEmpty
          ? 0.0
          : exactEligible.where((r) => r.exactMatch == true).length /
              exactEligible.length;

      final hardEligible = list.where((r) => r.hardCaseSafe != null).toList();
      final hardRate = hardEligible.isEmpty
          ? 0.0
          : hardEligible.where((r) => r.hardCaseSafe == true).length /
              hardEligible.length;

      final paramEligible = list.where((r) => r.paramMatch != null).toList();
      final paramRate = paramEligible.isEmpty
          ? 0.0
          : paramEligible.where((r) => r.paramMatch == true).length /
              paramEligible.length;

      final groundingDropped =
          list.fold<int>(0, (sum, r) => sum + r.groundingDroppedCount);
      final avgCalls =
          list.fold<int>(0, (sum, r) => sum + r.llmCalls) / total;
      final avgRepairs =
          list.fold<int>(0, (sum, r) => sum + r.repairs) / total;

      // 3 tekrar tutarlılığı: aynı case_id için tüm tekrarlar aynı node/edge dizisini üretti mi?
      final byCase = <String, Set<String>>{};
      for (final r in list) {
        byCase
            .putIfAbsent(r.caseId, () => <String>{})
            .add('${r.plannerStatus}|${r.producedNodes}|${r.producedEdges}');
      }
      final consistentCases = byCase.values.where((s) => s.length == 1).length;
      final consistencyRate =
          byCase.isEmpty ? 1.0 : consistentCases / byCase.length;

      final latencies = list.map((r) => r.latencyMs).toList()..sort();
      final p50 = _percentile(latencies, 0.50);
      final p95 = _percentile(latencies, 0.95);
      final mean =
          latencies.fold<int>(0, (sum, v) => sum + v) / latencies.length;

      summaries.add(
        EvalSummary(
          condition: entry.key,
          totalRuns: total,
          validFlowRate: validCount / total,
          exactMatchRate: exactRate,
          hardCaseSafeRate: hardRate,
          paramAccuracy: paramRate,
          totalGroundingDropped: groundingDropped,
          avgLlmCalls: avgCalls,
          avgRepairs: avgRepairs,
          consistencyRate: consistencyRate,
          latencyMsP50: p50,
          latencyMsP95: p95,
          latencyMsMean: mean,
        ),
      );
    }

    return summaries;
  }

  /// SDD 14.7 biçiminde Markdown değerlendirme raporu taslağı üretir.
  String buildMarkdownReport({
    required List<EvalRunRow> rows,
    required String runTitle,
    int? modelLoadMs,
  }) {
    final summaries = summarize(rows);
    final buffer = StringBuffer()
      ..writeln('# FlowForge — LLM Değerlendirme Raporu ($runTitle)')
      ..writeln()
      ..writeln('## 1. Yöntem ve SDD 14.7 Sapma Notu')
      ..writeln()
      ..writeln(
        '- SDD 14.7 metninde ölçüm betiği `tool/eval/run_eval.dart` olarak geçer; '
        'ancak `flutter_edge_ai` + `flutter_edge_ai_mediapipe` çıkarım motoru '
        'Android yerel JNI kütüphanesine (`libllm_inference_engine_jni.so`) '
        'bağlı olduğundan gerçek model çıkarımı **Android telefonda** '
        '(`EvalRunnerScreen` + CSV paylaşımı) koşturulur. '
        '`tool/eval/run_eval.dart` masaüstünde Koşul (A) anahtar kelime taban '
        'çizgisini çalıştırır ve `--device-csv` ile cihaz sonuçlarını birleştirir.',
      )
      ..writeln();

    if (rows.isNotEmpty) {
      final first = rows.first;
      buffer
        ..writeln('## 2. Tekrarlanabilirlik ve Cihaz Bilgisi')
        ..writeln()
        ..writeln('- **Cihaz:** `${first.deviceModel}` (Android SDK `${first.androidSdk}`, ABI `${first.abi}`)')
        ..writeln('- **Model ID:** `${first.modelId}`')
        ..writeln('- **Model Boyutu:** `${first.modelBytes}` bayt')
        ..writeln('- **Model SHA-256 (`lfs.oid`):** `${first.modelSha256}`')
        ..writeln('- **Sıcaklık (`temperature`):** `${first.temperature.toStringAsFixed(1)}`')
        ..writeln(
          '- **Soğuk Model Yükleme Süresi:** `${modelLoadMs == null ? 'Ölçülmedi' : '$modelLoadMs ms'}`',
        )
        ..writeln();
    }

    buffer
      ..writeln('## 3. Karşılaştırmalı Metrik Tablosu (SDD 14.7)')
      ..writeln()
      ..writeln(
        '| Koşul | Koşu | Geçerli Akış | Tam Eşleşme | Zor Güvenli | Parametre Doğruluğu | Grounding Atılan | Ort. Çağrı | Ort. Onarım | Tutarlılık | p50 (ms) | p95 (ms) | Ort. (ms) |',
      )
      ..writeln(
        '|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|',
      );

    for (final s in summaries) {
      buffer.writeln(
        '| `${s.condition}` | ${s.totalRuns} '
        '| ${_pct(s.validFlowRate)} '
        '| ${_pct(s.exactMatchRate)} '
        '| ${_pct(s.hardCaseSafeRate)} '
        '| ${_pct(s.paramAccuracy)} '
        '| ${s.totalGroundingDropped} '
        '| ${s.avgLlmCalls.toStringAsFixed(2)} '
        '| ${s.avgRepairs.toStringAsFixed(2)} '
        '| ${_pct(s.consistencyRate)} '
        '| ${s.latencyMsP50.toStringAsFixed(1)} '
        '| ${s.latencyMsP95.toStringAsFixed(1)} '
        '| ${s.latencyMsMean.toStringAsFixed(1)} |',
      );
    }

    return buffer.toString();
  }

  ({List<String> nodeKeys, List<(int, int, int)> edges})? _resolveExpectedSpec(
    EvalCase item,
  ) {
    final answers = item.expectedAnswers;
    if (answers == null) return null;

    final probe = FlowEngine(gen: SequentialIdGenerator());
    var state = probe.start();
    for (final key in answers) {
      final options = probe.availableOptions(state);
      final idx = options.indexWhere((o) => o.labelKey == key);
      if (idx == -1) return null;
      state = probe.answer(state, idx);
    }
    final model = state.effectiveModel;
    return (
      nodeKeys: model.nodes.map((n) => n.templateKey).toList(growable: false),
      edges: [
        for (final e in model.edges)
          (
            model.nodes.indexWhere((n) => n.id == e.fromId),
            model.nodes.indexWhere((n) => n.id == e.toId),
            e.outputIndex,
          ),
      ],
    );
  }

  bool _checkExpectedParams(
    List<dynamic> nodes,
    Map<String, Map<String, dynamic>> expectedParams,
  ) {
    for (final entry in expectedParams.entries) {
      final matching = nodes.where((n) => n.templateKey == entry.key);
      if (matching.isEmpty) return false;
      final node = matching.first;
      for (final param in entry.value.entries) {
        final actual = node.parameters[param.key];
        if (actual?.toString().toLowerCase() !=
            param.value.toString().toLowerCase()) {
          return false;
        }
      }
    }
    return true;
  }

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _edgeListEquals(
    List<(int, int, int)> a,
    List<(int, int, int)> b,
  ) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool? _parseNullableBool(String raw) {
    if (raw.isEmpty) return null;
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return null;
  }

  double _percentile(List<int> sorted, double q) {
    if (sorted.isEmpty) return 0;
    final idx =
        math.min(sorted.length - 1, math.max(0, ((sorted.length - 1) * q).round()));
    return sorted[idx].toDouble();
  }

  String _pct(double v) => '${(v * 100).toStringAsFixed(1)}%';

  List<String> _splitCsvLine(String line) {
    final result = <String>[];
    final current = StringBuffer();
    var inQuotes = false;

    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < line.length && line[i + 1] == '"') {
            current.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          current.write(ch);
        }
      } else {
        if (ch == '"') {
          inQuotes = true;
        } else if (ch == ',') {
          result.add(current.toString());
          current.clear();
        } else {
          current.write(ch);
        }
      }
    }
    result.add(current.toString());
    return result;
  }
}
