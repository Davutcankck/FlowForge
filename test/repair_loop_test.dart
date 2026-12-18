import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/ai/flow_planner.dart';
import 'package:flowforge/core/export/validator.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/models/workflow_model.dart';
import 'package:flowforge/core/models/workflow_node.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'package:flowforge/core/questions/flow_state.dart';

void main() {
  group('Onarım Turu — V-04 Sıkı Yeniden Çıkarma ve Savunma Hata Onarımı (Faz 9 a, g)',
      () {
    test(
        'V-04: ilk parametre çıkarmada zorunlu url boş kalırsa daha sıkı prompt ile yeniden dener ve V-04 uyarısını giderir',
        () async {
      const request =
          'Webhook /kargo-takip gelince https://api.kargo.com/durum adresine istek at ve Telegram ile bildir.';

      // 5 seçim + 2 ilk çıkarma (httpRequest boş döner -> V-04 oluşur!) + 1 sıkı V-04 yeniden çıkarma
      final client = FakeLlmClient(
        responses: const [
          '0', // trigger.webhook
          '0', // action.httpRequest
          '0', // cond.none
          '1', // out.telegram
          '0', // branch.end
          '{"path": "kargo-takip"}', // webhook OK
          '{}', // httpRequest ilk denemede kaçırdı -> V-04!
          '{"url": "https://api.kargo.com/durum"}', // sıkı V-04 yeniden çıkarma!
        ],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: engine,
        client: client,
        extractParameters: true,
        maxRepairRounds: 2,
      );

      final result = await planner.planStepByStep(request);
      expect(result.status, PlannerStatus.completed);
      expect(result.repairCount, 1);

      final httpNode = result.state.effectiveModel.nodes
          .firstWhere((n) => n.templateKey == 'httpRequest');
      expect(httpNode.parameters['url'], 'https://api.kargo.com/durum');

      final issues = const Validator().validate(result.state.effectiveModel);
      expect(issues.where((i) => i.code == 'V-04'), isEmpty);
    });

    test(
        'V-04: kullanıcı metninde URL yoksa sıkı yeniden çıkarma uydurma URL yazmaz ve 1 deneme sonunda tamamlanır',
        () async {
      const request = 'Webhook gelince bir HTTP isteği gönder ve Telegram ile bildir.';

      final client = FakeLlmClient(
        responses: const [
          '0',
          '0',
          '0',
          '1',
          '0',
          '{}', // webhook path metinde yok -> default 'my-hook' zaten dolu
          '{}', // httpRequest ilk deneme boş -> V-04
          '{"url": "https://uydurma.ornek.com/api"}', // sıkı deneme uydurdu -> grounding atar!
        ],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: engine,
        client: client,
        extractParameters: true,
        maxRepairRounds: 2,
      );

      final result = await planner.planStepByStep(request);
      expect(result.status, PlannerStatus.completed);
      expect(result.repairCount, 1);

      final httpNode = result.state.effectiveModel.nodes
          .firstWhere((n) => n.templateKey == 'httpRequest');
      expect(httpNode.parameters['url'], '');
    });

    test(
        'savunma amaçlı hata onarımı: yapay geçersiz state (V-01 tetikleyicisiz model) verildiğinde hata kodunu prompt içine koyar ve FlowEngine üzerinden onarır',
        () async {
      // Yapay geçersiz state: currentQuestionId == null ama modelde yalnızca action var (V-01 hatası!)
      final brokenModel = WorkflowModel(
        id: 'wf-broken',
        name: 'Broken',
        nodes: const [
          WorkflowNode(
            id: 'orphan-http',
            templateKey: 'httpRequest',
            name: 'HTTP Request',
            parameters: {'url': 'https://api.ornek.com', 'method': 'GET'},
            position: Offset.zero,
          ),
        ],
        edges: const [],
        updatedAt: DateTime.utc(2026, 1, 1),
      );
      final brokenState = FlowState(
        model: brokenModel,
        currentQuestionId: null,
        activeBranch: null,
        branchStack: const [],
      );

      // 1. onarım turunda FlowEngine.start() üzerinden Senaryo A seçimleriyle düzeltir
      final client = FakeLlmClient(
        responses: const ['0', '0', '0', '1', '0'],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: engine,
        client: client,
        maxRepairRounds: 2,
      );

      final result = await planner.planStepByStep(
        'Webhook gelince HTTP isteği at ve Telegram ile bildir.',
        initialState: brokenState,
      );

      expect(result.status, PlannerStatus.completed);
      expect(result.repairCount, 1);
      expect(result.validationIssues.hasErrors, isFalse);
      expect(
        client.recordedPrompts.first,
        contains('V-01'),
      );
    });

    test(
        'savunma amaçlı hata onarımı: Validator hatası 2 tur sonunda düzelmezse tam 2 turda durur (sonsuz döngüye girmez) ve fallbackToWizard döner',
        () async {
      // Her zaman hata döndüren sahte Validator ile maxRepairRounds = 2 sınırını kesin doğrula
      final alwaysErrorValidator = _AlwaysErrorValidator();

      // İlk planlama (5 çağrı) + 1. onarım turu (5 çağrı) + 2. onarım turu (5 çağrı) = 15 çağrıda durmalı!
      // Kuyruğa fazladan cevaplar koyuyoruz; sınırı aşarsa fazladan tüketir ve test kırılır (M9-2).
      final client = FakeLlmClient(
        responses: const [
          // Başlangıç turu
          '0', '0', '0', '1', '0',
          // Onarım turu 1
          '0', '0', '0', '1', '0',
          // Onarım turu 2
          '0', '0', '0', '1', '0',
          // Eğer 3. tura girerse tüketilecek tuzak cevaplar
          '0', '0', '0', '1', '0',
          '0', '0', '0', '1', '0',
        ],
      );
      final engine = FlowEngine(gen: SequentialIdGenerator());
      final planner = FlowPlanner(
        engine: engine,
        client: client,
        validator: alwaysErrorValidator,
        maxRepairRounds: 2,
      );

      final result = await planner.planStepByStep(
        'Webhook gelince HTTP isteği at ve Telegram ile bildir.',
      );

      expect(result.status, PlannerStatus.fallbackToWizard);
      expect(result.repairCount, 2);
      expect(result.llmCallCount, 15);
      expect(result.validationIssues.hasErrors, isTrue);
    });
  });
}

class _AlwaysErrorValidator extends Validator {
  const _AlwaysErrorValidator();

  @override
  List<ValidationIssue> validate(WorkflowModel model) {
    return const [
      ValidationIssue(
        code: 'V-07',
        severity: ValidationSeverity.error,
        nodeId: 'id-2',
        message: 'Yapay test hatası: gelen bağlantı sayısı geçersiz.',
      ),
    ];
  }
}

// Offset sabiti için saf Dart yardımcısı (flutter/painting bağımlılığı gerekmesin diye dart:ui üzerinden).
// ignore_for_file: prefer_const_constructors
