import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/eval_harness.dart';
import 'package:flowforge/core/ai/eval_models.dart';
import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/ai/keyword_baseline_client.dart';
import 'package:flowforge/core/ai/param_extractor.dart';
import 'package:flowforge/core/l10n/app_strings.dart';

void main() {
  const deviceInfo = EvalDeviceInfo(
    deviceModel: 'TestDevice-X1',
    androidSdk: 34,
    abi: 'arm64-v8a',
    modelId: 'qwen2.5-0.5b-instruct-q8-ekv1280',
    modelBytes: 546660344,
    modelSha256:
        'e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2',
  );

  group('ParamExtractor Grounding Sayacı (Faz 10 c)', () {
    test('şema/biçim kontrolünü geçip grounding aşamasında elenen değerleri sayar',
        () {
      const extractor = ParamExtractor();
      final report = extractor.extractWithReport(
        rawResponse:
            '{"url": "https://api.uydurma.example.com/v1", "method": "POST"}',
        templateKey: 'httpRequest',
        userRequest: 'Webhook gelince bir HTTP isteği gönder.',
      );

      expect(report.params, {'method': 'POST'});
      expect(report.droppedByGroundingKeys, ['url']);
    });
  });

  group('KeywordBaselineLlmClient & EvalHarness (Faz 10 a, c, d)', () {
    test(
        'repeats = 3, exact_match (edge dahil), param_accuracy, grounding_dropped_count ve CSV round-trip doğru çalışır',
        () async {
      const harness = EvalHarness();
      final cases = <EvalCase>[
        const EvalCase(
          id: 'eval-tr-1',
          split: EvalSplit.dev,
          lang: AppLang.tr,
          category: 'S1',
          prompt:
              'Webhook /siparis gelince https://api.ornek.com/orders adresine POST gönder ve Telegram ile bildir.',
          expectedAnswers: [
            'trigger.webhook',
            'action.httpRequest',
            'cond.none',
            'out.telegram',
            'branch.end',
          ],
          expectedParams: {
            'webhook': {'path': 'siparis'},
            'httpRequest': {
              'url': 'https://api.ornek.com/orders',
              'method': 'POST',
            },
          },
        ),
        const EvalCase(
          id: 'eval-z1-1',
          split: EvalSplit.test,
          lang: AppLang.tr,
          category: 'Z1',
          prompt: 'Webhook gelince HTTP isteği at ve Telegram ile bildir.',
          expectedAnswers: [
            'trigger.webhook',
            'action.httpRequest',
            'cond.none',
            'out.telegram',
            'branch.end',
          ],
        ),
      ];

      // Koşul C: 3 tekrar x (eval-tr-1: 5+2=7 çağrı, eval-z1-1: 5+2+1 V-04=8 çağrı)
      final responses = <String>[
        for (var r = 0; r < 3; r++) ...[
          // eval-tr-1 (tam eşleşme + geçerli parametre)
          '0', '0', '0', '1', '0',
          '{"path": "siparis"}',
          '{"url": "https://api.ornek.com/orders", "method": "POST"}',
          // eval-z1-1 (uydurma URL grounding tarafından atılır!)
          '0', '0', '0', '1', '0',
          '{}',
          '{"url": "https://uydurma.example.org/x"}',
          '{}', // V-04 sıkı yeniden çıkarma
        ],
      ];

      final rows = await harness.runCondition(
        condition: EvalCondition.localStepByStepWithRepair,
        cases: cases,
        client: FakeLlmClient(responses: responses),
        deviceInfo: deviceInfo,
        repeats: 3,
        timestampUtc: DateTime.utc(2026, 12, 18, 12, 0),
      );

      expect(rows.length, 6);
      expect(rows.every((r) => r.validFlow), isTrue);
      expect(rows.every((r) => r.exactMatch == true), isTrue);
      expect(rows.where((r) => r.caseId == 'eval-tr-1').every((r) => r.paramMatch == true), isTrue);
      expect(
        rows
            .where((r) => r.caseId == 'eval-z1-1')
            .every((r) => r.groundingDroppedCount == 1),
        isTrue,
      );

      final csv = harness.toCsv(rows);
      expect(csv, contains('e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2'));
      expect(csv, contains('TestDevice-X1'));

      final parsed = harness.parseCsv(csv);
      expect(parsed.length, 6);
      expect(parsed.first.caseId, 'eval-tr-1');
      expect(parsed.first.groundingDroppedCount, 0);
      expect(parsed.last.groundingDroppedCount, 1);

      final summaries = harness.summarize(parsed);
      expect(summaries.length, 1);
      final summary = summaries.single;
      expect(summary.totalRuns, 6);
      expect(summary.validFlowRate, 1.0);
      expect(summary.exactMatchRate, 1.0);
      expect(summary.totalGroundingDropped, 3);
      expect(summary.consistencyRate, 1.0);

      final report = harness.buildMarkdownReport(
        rows: parsed,
        runTitle: 'Unit Test Report',
        modelLoadMs: 1200,
      );
      expect(report, contains('SDD 14.7'));
      expect(report, contains('TestDevice-X1'));
      expect(report, contains('1200'));
    });

    test('KeywordBaselineLlmClient (Koşul A) Senaryo A isteğini LLM olmadan tamamlar',
        () async {
      const harness = EvalHarness();
      const linearCase = EvalCase(
        id: 'kw-tr-1',
        split: EvalSplit.dev,
        lang: AppLang.tr,
        category: 'S1',
        prompt:
            'Webhook gelince bir HTTP isteği gönder ve sonucu Telegram ile bildir.',
        expectedAnswers: [
          'trigger.webhook',
          'action.httpRequest',
          'cond.none',
          'out.telegram',
          'branch.end',
        ],
      );

      final rows = await harness.runCondition(
        condition: EvalCondition.keywordBaseline,
        cases: const [linearCase],
        client: const KeywordBaselineLlmClient(),
        deviceInfo: deviceInfo,
        repeats: 1,
      );

      expect(rows.length, 1);
      expect(rows.single.validFlow, isTrue);
      expect(rows.single.exactMatch, isTrue);
    });

    test('exact_match: tek çocuklu IF true vs false dalı farklı olduğunda (düğümler aynı, edge farklı) false döner',
        () async {
      const harness = EvalHarness();
      const ifCase = EvalCase(
        id: 'if-edge-check',
        split: EvalSplit.dev,
        lang: AppLang.tr,
        category: 'S3',
        prompt: 'Webhook gelince HTTP at; doğruysa Telegram, yanlışsa boş bırak.',
        expectedAnswers: [
          'trigger.webhook',
          'action.httpRequest',
          'cond.if',
          'out.telegram',
          'branch.end',
          'branch.empty',
        ],
      );

      // Model true dalını boş bırakıp Telegram'ı false dalına (outputIndex: 1) koyuyor.
      // Düğüm dizisi birebir aynı, yalnızca edge outputIndex (0 vs 1) farklı!
      final wrongBranchClient = FakeLlmClient(
        responses: const ['0', '0', '1', '4', '1', '0'],
      );
      final rows = await harness.runCondition(
        condition: EvalCondition.localStepByStep,
        cases: const [ifCase],
        client: wrongBranchClient,
        deviceInfo: deviceInfo,
        repeats: 1,
      );

      expect(rows.single.validFlow, isTrue);
      expect(rows.single.exactMatch, isFalse);
    });
  });
}
