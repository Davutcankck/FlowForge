import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/features/preview/preview_screen.dart';
import 'package:flowforge/features/prompt/prompt_controller.dart';
import 'package:flowforge/features/prompt/prompt_screen.dart';
import 'package:flowforge/features/wizard/flow_controller.dart';
import 'package:flowforge/services/local_llm_client.dart';
import 'package:flowforge/services/model_descriptor.dart';
import 'package:flowforge/services/model_manager.dart';

class _ControllableInferenceEngine implements LocalInferenceEngine {
  int loadCount = 0;
  int unloadCount = 0;
  int generateCount = 0;

  Completer<String>? pendingFirstCall;
  final List<String> secondRunResponses = <String>[
    '0', // trigger.webhook
    '0', // action.httpRequest
    '0', // cond.none
    '1', // out.telegram
    '0', // branch.end
    '{"path": "siparis-geldi"}',
    '{"url": "https://api.ornek.com/siparis", "method": "POST"}',
  ];
  int _secondRunCursor = 0;

  @override
  Future<void> loadModel(String modelFilePath) async {
    loadCount++;
  }

  @override
  Future<String> generate(String prompt, {required int maxTokens}) async {
    generateCount++;
    final blocker = pendingFirstCall;
    if (blocker != null && !blocker.isCompleted) {
      return blocker.future;
    }
    if (_secondRunCursor < secondRunResponses.length) {
      return secondRunResponses[_secondRunCursor++];
    }
    return '{}';
  }

  @override
  Future<void> unloadModel() async {
    unloadCount++;
    final blocker = pendingFirstCall;
    if (blocker != null && !blocker.isCompleted) {
      blocker.completeError(const LocalLlmException('İptal edildi'));
    }
  }
}

void main() {
  final payload = utf8.encode('cancel-restart-widget-model');
  final payloadSha = sha256.convert(payload).toString();
  final descriptor = ModelDescriptor(
    id: 'cancel-test-qwen',
    displayName: 'Qwen2.5-0.5B-Instruct (INT8)',
    url: 'https://example.org/qwen.task',
    fileName: 'qwen.task',
    expectedBytes: payload.length,
    sha256: payloadSha,
    licenseId: 'Apache-2.0',
    licenseSummary: 'Apache License 2.0',
  );

  group('PromptScreen Planlama İptali ve Yeniden Başlatma (Faz 9 #2 & Not 2)',
      () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('flowforge_cancel_ui_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets(
      'planlama iptal edildikten sonra yeniden planlama başlatılabilir (model yeniden yüklenir, kilitlenme yok, önceki FlowState korunur)',
      (tester) async {
        final modelFile = File('${tempDir.path}/${descriptor.fileName}')
          ..writeAsBytesSync(payload);
        final manager = ModelManager(
          descriptor: descriptor,
          modelsDirectoryProvider: () async => tempDir,
        );
        addTearDown(manager.dispose);
        await manager.refreshStatus();

        final controllableEngine = _ControllableInferenceEngine()
          ..pendingFirstCall = Completer<String>();
        addTearDown(() {
          final pending = controllableEngine.pendingFirstCall;
          if (pending != null && !pending.isCompleted) {
            pending.complete('0');
          }
        });
        final localClient = LocalLlmClient(
          resolveModelPath: () async => modelFile.path,
          engine: controllableEngine,
        );

        final container = ProviderContainer(
          overrides: [
            idGeneratorProvider.overrideWithValue(SequentialIdGenerator()),
            modelDescriptorProvider.overrideWithValue(descriptor),
            modelManagerProvider.overrideWithValue(manager),
            localLlmClientProvider.overrideWithValue(localClient),
            activeLlmClientProvider.overrideWithValue(localClient),
          ],
        );
        addTearDown(container.dispose);

        // Önceden var olan bir FlowState oluştur (1 seçim yapılmış: schedule tetikleyicisi)
        container.read(flowControllerProvider.notifier).startNewWorkflow();
        container.read(flowControllerProvider.notifier).answer(1);
        final preservedStateBeforeCancel =
            container.read(flowControllerProvider);
        expect(
          preservedStateBeforeCancel.effectiveModel.nodes.single.templateKey,
          'schedule',
        );

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PromptScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Planlamayı başlat -> ilk LLM çağrısında beklerken ilerleme kartı ve İptal düğmesi görünmeli
        await tester.enterText(
          find.byKey(const Key('prompt_input_field')),
          'Webhook /siparis-geldi gelince https://api.ornek.com/siparis adresine POST at ve Telegram ile bildir.',
        );
        await tester.tap(find.byKey(const Key('generate_workflow_button')));
        await tester.pump();

        expect(controllableEngine.loadCount, 1);
        expect(localClient.isLoaded, isTrue);
        expect(find.byKey(const Key('planning_progress_card')), findsOneWidget);
        expect(find.byKey(const Key('cancel_planning_button')), findsOneWidget);

        // İptal düğmesine bas -> model bellekten bırakılmalı, önceki FlowState birebir korunmalı!
        await tester.tap(find.byKey(const Key('cancel_planning_button')));
        await tester.pumpAndSettle();

        expect(controllableEngine.unloadCount, 1);
        expect(localClient.isLoaded, isFalse);
        expect(find.byType(PromptScreen), findsOneWidget);
        expect(find.byKey(const Key('planning_progress_card')), findsNothing);
        expect(
          container.read(flowControllerProvider).toJson(),
          preservedStateBeforeCancel.toJson(),
        );

        // 2. Kilitlenme yok: Hemen ardından yeniden planlama başlatılabilir, model yeniden yüklenir ve tamamlanır!
        controllableEngine.pendingFirstCall = null;
        await tester.tap(find.byKey(const Key('generate_workflow_button')));
        await tester.pumpAndSettle();

        expect(controllableEngine.loadCount, 2);
        expect(find.byType(PreviewScreen), findsOneWidget);

        final plannedModel = container.read(effectiveWorkflowProvider);
        expect(
          plannedModel.nodes.map((n) => n.templateKey).toList(),
          ['webhook', 'httpRequest', 'telegram'],
        );
        final httpNode = plannedModel.nodes
            .firstWhere((n) => n.templateKey == 'httpRequest');
        expect(httpNode.parameters['url'], 'https://api.ornek.com/siparis');
        expect(httpNode.parameters['method'], 'POST');
      },
    );
  });
}
