import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/eval_dataset.dart';
import 'package:flowforge/core/ai/eval_harness.dart';
import 'package:flowforge/core/ai/eval_models.dart';
import 'package:flowforge/core/ai/keyword_baseline_client.dart';
import 'package:flowforge/services/model_descriptor.dart';

/// Masaüstü LLM Değerlendirme Çalıştırıcısı (SDD 14.7 & FR-20).
///
/// Not: `lib/core/` içinde `dart:ui` (`Offset`) kullanıldığından masaüstü
/// çalıştırıcısı `dart run` yerine Flutter test VM'i ile çalıştırılır:
///   flutter test tool/eval/run_eval.dart
///
/// Opsiyonel ortam değişkenleri (`--dart-define`):
///   - `EVAL_SPLIT=dev|test|all` (varsayılan: `all`)
///   - `EVAL_REPEATS=3` (varsayılan: `3`)
///   - `EVAL_DEVICE_CSV=docs/device.csv` (telefondan paylaşılan B/C/D CSV)
///   - `EVAL_OUT_CSV=docs/eval_baseline_desktop.csv`
///   - `EVAL_OUT_REPORT=docs/eval_baseline_report.md`
void main() {
  const splitArg = String.fromEnvironment('EVAL_SPLIT', defaultValue: 'all');
  const repeats = int.fromEnvironment('EVAL_REPEATS', defaultValue: 3);
  const deviceCsvPath = String.fromEnvironment('EVAL_DEVICE_CSV');
  const outCsvPath = String.fromEnvironment(
    'EVAL_OUT_CSV',
    defaultValue: 'docs/eval_baseline_desktop.csv',
  );
  const outReportPath = String.fromEnvironment(
    'EVAL_OUT_REPORT',
    defaultValue: 'docs/eval_baseline_report.md',
  );

  test('SDD 14.7 Koşul A taban çizgisi ölçümü ve cihaz CSV birleştirme', () async {
    final cases = switch (splitArg) {
      'dev' => nlEvalDataset.where((c) => c.split == EvalSplit.dev).toList(),
      'test' => nlEvalDataset.where((c) => c.split == EvalSplit.test).toList(),
      _ => nlEvalDataset,
    };

    final harness = const EvalHarness();
    final desktopInfo = EvalDeviceInfo(
      deviceModel: 'Desktop (${Platform.operatingSystem})',
      androidSdk: 0,
      abi: 'desktop',
      modelId: defaultLocalModelDescriptor.id,
      modelBytes: defaultLocalModelDescriptor.expectedBytes,
      modelSha256: defaultLocalModelDescriptor.sha256,
      temperature: 0.0,
    );

    final rows = <EvalRunRow>[
      ...await harness.runCondition(
        condition: EvalCondition.keywordBaseline,
        cases: cases,
        client: const KeywordBaselineLlmClient(),
        deviceInfo: desktopInfo,
        repeats: repeats,
      ),
    ];

    if (deviceCsvPath.isNotEmpty) {
      final file = File(deviceCsvPath);
      expect(file.existsSync(), isTrue, reason: 'device CSV missing: $deviceCsvPath');
      rows.addAll(harness.parseCsv(file.readAsStringSync()));
    }

    final csv = harness.toCsv(rows);
    final report = harness.buildMarkdownReport(
      rows: rows,
      runTitle: 'Split: $splitArg, Repeats: $repeats',
    );

    File(outCsvPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(csv);
    File(outReportPath)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(report);

    stdout.writeln(report);
  });
}
