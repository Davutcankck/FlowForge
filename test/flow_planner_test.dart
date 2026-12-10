import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/ai/flow_planner.dart';
import 'package:flowforge/core/export/validator.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'fixtures/answer_key_helper.dart';
import 'fixtures/nl_prompts.dart';
import 'fixtures/scenarios.dart';

/// Bir [Scenario] için beklenen sayısal cevap dizisini hesaplar.
List<String> _scriptedResponsesForScenario(Scenario scenario) {
  final probeEngine = FlowEngine(gen: SequentialIdGenerator());
  var probeState = probeEngine.start();
  final responses = <String>[];
  for (final label in scenario.answers) {
    final options = probeEngine.availableOptions(probeState);
    final idx = answerKey(options, label);
    responses.add('$idx');
    probeState = probeEngine.answer(probeState, idx);
  }
  return responses;
}

void main() {
  group('FlowPlanner (Adım Adım Mod — Faz 7)', () {
    test('FakeLlmClient ile Senaryo A (lineer) birebir ve geçerli üretilir',
        () async {
      final nlCase =
          nlPromptFixtures.firstWhere((c) => c.id == 'nl-tr-linear-01');
      final scripted = _scriptedResponsesForScenario(nlCase.expectedScenario);
      expect(scripted, ['0', '0', '0', '1', '0']);

      final client = FakeLlmClient(responses: scripted);
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(engine: engine, client: client);

      final result = await planner.planStepByStep(nlCase.prompt);

      expect(result.status, PlannerStatus.completed);
      expect(result.isComplete, isTrue);
      expect(result.llmCallCount, 5);
      expect(result.retryCount, 0);
      expect(result.selectedOptionKeys, scenarioLinear.answers);

      final model = result.state.effectiveModel;
      expect(
        model.nodes.map((n) => n.templateKey).toList(),
        scenarioLinear.expectedNodeKeys,
      );
      expect(model.edges.length, scenarioLinear.expectedEdges.length);

      final issues = const Validator().validate(model);
      expect(issues.hasErrors, isFalse);
    });

    test('FakeLlmClient ile Senaryo B (IF dallanmalı) birebir ve geçerli üretilir',
        () async {
      final nlCase = nlPromptFixtures.firstWhere((c) => c.id == 'nl-tr-if-01');
      final scripted = _scriptedResponsesForScenario(nlCase.expectedScenario);
      expect(scripted, ['0', '0', '1', '0', '0', '1', '0']);

      final client = FakeLlmClient(responses: scripted);
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(engine: engine, client: client);

      final result = await planner.planStepByStep(nlCase.prompt);

      expect(result.status, PlannerStatus.completed);
      expect(result.isComplete, isTrue);
      expect(result.llmCallCount, 7);
      expect(result.retryCount, 0);
      expect(result.selectedOptionKeys, scenarioIfBranch.answers);

      final model = result.state.effectiveModel;
      expect(
        model.nodes.map((n) => n.templateKey).toList(),
        scenarioIfBranch.expectedNodeKeys,
      );
      final actualEdges = [
        for (final e in model.edges)
          (
            model.nodes.indexWhere((n) => n.id == e.fromId),
            model.nodes.indexWhere((n) => n.id == e.toId),
            e.outputIndex,
          ),
      ];
      expect(actualEdges, scenarioIfBranch.expectedEdges);

      final issues = const Validator().validate(model);
      expect(issues.hasErrors, isFalse);
    });

    test(
        'geçersiz ve sınır dışı cevaplardan sonra 3. denemede toparlayıp akışı tamamlar',
        () async {
      // İlk soruda 2 hatalı cevap ('anlamsız', '99'), 3. denemede geçerli '0';
      // kalan 4 adımda geçerli cevaplar.
      final client = FakeLlmClient(
        responses: const ['anlamsız cevap', '99', '0', '0', '0', '1', '0'],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(engine: engine, client: client);

      final result = await planner.planStepByStep(
        'Webhook gelince HTTP isteği at ve Telegram ile bildir.',
      );

      expect(result.status, PlannerStatus.completed);
      expect(result.isComplete, isTrue);
      expect(result.llmCallCount, 7);
      expect(result.retryCount, 2);
      expect(result.selectedOptionKeys, scenarioLinear.answers);
    });

    test(
        'aynı soruda 3 başarısız denemeden sonra çökmez; o adımda fallbackToWizard döner',
        () async {
      // İlk soru ('0' -> webhook) başarılı; ikinci soruda 3 kez üst üste geçersiz cevap.
      final client = FakeLlmClient(
        responses: const ['0', 'bilmiyorum', '-4', '999', '0'],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(engine: engine, client: client);

      final result = await planner.planStepByStep('Webhook sonrası bir şey yap');

      expect(result.status, PlannerStatus.fallbackToWizard);
      expect(result.isComplete, isFalse);
      // 1 (ilk soru) + 3 (ikinci sorudaki deneme sınırı) = 4 çağrıda durmalı; 5. cevabı tüketmemeli
      expect(result.llmCallCount, 4);
      expect(result.retryCount, 3);
      expect(result.state.currentQuestionId, 'q_action');
      expect(result.selectedOptionKeys, ['trigger.webhook']);
      expect(result.state.effectiveModel.nodes.single.templateKey, 'webhook');
      expect(result.failureReason, isNotNull);
    });

    test(
        'LlmClient istisna fırlattığında veya boş kullanıcı metni verildiğinde çökmeden sihirbaza düşer',
        () async {
      final throwingClient = FakeLlmClient(
        onComplete: (_, _) async => throw Exception('Model yüklenemedi'),
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(engine: engine, client: throwingClient);

      final errorResult = await planner.planStepByStep('Webhook kur');
      expect(errorResult.status, PlannerStatus.fallbackToWizard);
      expect(errorResult.llmCallCount, 3);
      expect(errorResult.state.currentQuestionId, 'q_trigger');

      final emptyResult = await planner.planStepByStep('   ');
      expect(emptyResult.status, PlannerStatus.fallbackToWizard);
      expect(emptyResult.llmCallCount, 0);
      expect(emptyResult.state.currentQuestionId, 'q_trigger');
    });
  });
}
