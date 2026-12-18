import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/ai/flow_planner.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'fixtures/scenarios.dart';

void main() {
  group('FlowPlanner Tek Seferde Plan Modu — planOneShot (Faz 9 f, g)', () {
    test(
        'geçerli labelKey dizisiyle Senaryo A ve Senaryo B tek LLM çağrısında birebir üretilir',
        () async {
      final clientA = FakeLlmClient(
        responses: const [
          '["trigger.webhook", "action.httpRequest", "cond.none", "out.telegram", "branch.end"]',
        ],
      );
      final plannerA = FlowPlanner(
        engine: FlowEngine(gen: SequentialIdGenerator()),
        client: clientA,
      );

      final resA = await plannerA.planOneShot(
        'Webhook gelince HTTP isteği at ve Telegram ile bildir.',
      );

      expect(resA.status, PlannerStatus.completed);
      expect(resA.modeUsed, PlannerMode.oneShot);
      expect(resA.fellBackToStepByStep, isFalse);
      expect(resA.llmCallCount, 1);
      expect(resA.appliedOneShotSteps, 5);
      expect(resA.selectedOptionKeys, scenarioLinear.answers);
      expect(
        resA.state.effectiveModel.nodes.map((n) => n.templateKey).toList(),
        scenarioLinear.expectedNodeKeys,
      );

      final clientB = FakeLlmClient(
        responses: const [
          '''
```json
[
  "trigger.webhook",
  "action.httpRequest",
  "cond.if",
  "out.googleSheets",
  "branch.end",
  "out.telegram",
  "branch.end"
]
```
''',
        ],
      );
      final plannerB = FlowPlanner(
        engine: FlowEngine(gen: SequentialIdGenerator()),
        client: clientB,
      );

      final resB = await plannerB.planOneShot(
        'Webhook gelince HTTP isteği at; doğruysa Google Sheets, değilse Telegram.',
      );

      expect(resB.status, PlannerStatus.completed);
      expect(resB.fellBackToStepByStep, isFalse);
      expect(resB.llmCallCount, 1);
      expect(resB.appliedOneShotSteps, 7);
      expect(resB.selectedOptionKeys, scenarioIfBranch.answers);
    });

    test(
        'ilk geçersiz veya o soruda kapalı labelKey adımında geçerli önek korunur ve kalan kısım adım adım modla tamamlanır',
        () async {
      // trigger.schedule seçildikten sonra out.respondToWebhook availableOptions içinde GİZLİDİR!
      // İlk 3 adım ('trigger.schedule', 'action.httpRequest', 'cond.none') geçerli uygulanmalı;
      // 4. adımdaki 'out.respondToWebhook' reddedilip q_output sorusundan itibaren adım adım moda düşmeli.
      final client = FakeLlmClient(
        responses: const [
          '["trigger.schedule", "action.httpRequest", "cond.none", "out.respondToWebhook", "branch.end"]',
          '1', // q_output -> out.telegram (adım adım mod)
          '0', // q_branch_continue -> branch.end (adım adım mod)
        ],
      );
      final planner = FlowPlanner(
        engine: FlowEngine(gen: SequentialIdGenerator()),
        client: client,
      );

      final result = await planner.planOneShot(
        'Her saat HTTP isteği at ve sonucu Telegram ile gönder.',
      );

      expect(result.status, PlannerStatus.completed);
      expect(result.modeUsed, PlannerMode.oneShot);
      expect(result.fellBackToStepByStep, isTrue);
      expect(result.appliedOneShotSteps, 3);
      expect(result.llmCallCount, 3);
      expect(
        result.selectedOptionKeys,
        [
          'trigger.schedule',
          'action.httpRequest',
          'cond.none',
          'out.telegram',
          'branch.end',
        ],
      );
    });

    test(
        'planOneShot en fazla 20 adım uygular; 20 adım aşılırsa kalan kısım adım adım moda bırakılır',
        () async {
      // 4 başlangıç adımı + 20 adet q_branch_continue içinde 'action.httpRequest' + 'branch.end' = 25 adım!
      final twentyFiveSteps = <String>[
        'trigger.webhook',
        'action.httpRequest',
        'cond.none',
        'out.telegram',
        for (var i = 0; i < 20; i++) 'action.httpRequest',
        'branch.end',
      ];
      final oneShotJson =
          '[${twentyFiveSteps.map((k) => '"$k"').join(', ')}]';

      final client = FakeLlmClient(
        responses: [
          oneShotJson,
          '0', // 21. adımda adım adım moda düşer: q_branch_continue seçeneği 0 -> branch.end!
        ],
      );
      final planner = FlowPlanner(
        engine: FlowEngine(gen: SequentialIdGenerator()),
        client: client,
      );

      final result = await planner.planOneShot(
        'Webhook gelince art arda HTTP istekleri çalıştır ve Telegram ile bitir.',
      );

      expect(result.status, PlannerStatus.completed);
      expect(result.appliedOneShotSteps, 20);
      expect(result.fellBackToStepByStep, isTrue);
      // 1 (oneshot) + 1 (20 adım sonrası kalan q_branch_continue sorusu) = 2 LLM çağrısı
      expect(result.llmCallCount, 2);
      expect(result.selectedOptionKeys.length, 21);
      expect(result.selectedOptionKeys.last, 'branch.end');
    });

    test(
        'bozuk veya boş tek seferlik çıktıda adım adım moda düşer; o da başarısız olursa sihirbaza gider',
        () async {
      final failClient = FakeLlmClient(
        responses: const [
          'Bozuk çıktı []',
          'geçersiz-1',
          'geçersiz-2',
          'geçersiz-3',
        ],
      );
      final planner = FlowPlanner(
        engine: FlowEngine(gen: SequentialIdGenerator()),
        client: failClient,
      );

      final result = await planner.planOneShot('Anlaşılmayan istek');
      expect(result.status, PlannerStatus.fallbackToWizard);
      expect(result.fellBackToStepByStep, isTrue);
      expect(result.appliedOneShotSteps, 0);
    });
  });
}
