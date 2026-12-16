import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:flowforge/core/ai/fake_llm_client.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/features/preview/preview_screen.dart';
import 'package:flowforge/features/prompt/model_download_screen.dart';
import 'package:flowforge/features/prompt/prompt_controller.dart';
import 'package:flowforge/features/prompt/prompt_screen.dart';
import 'package:flowforge/features/settings/settings_screen.dart';
import 'package:flowforge/features/wizard/flow_controller.dart';
import 'package:flowforge/features/wizard/wizard_screen.dart';
import 'package:flowforge/main.dart';
import 'package:flowforge/services/local_llm_client.dart';
import 'package:flowforge/services/model_descriptor.dart';
import 'package:flowforge/services/model_manager.dart';
import 'package:flowforge/services/storage_service.dart';
import 'package:flowforge/features/saved/saved_workflows_controller.dart';

class _CountingHttpClient extends http.BaseClient {
  _CountingHttpClient({required this.payload});

  final List<int> payload;
  int requestCount = 0;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    return http.StreamedResponse(
      Stream<List<int>>.value(payload),
      200,
      contentLength: payload.length,
    );
  }
}

class _ThrowingLlmClient extends FakeLlmClient {
  @override
  Future<String> complete(String prompt, {int maxTokens = 64}) async {
    throw const LocalLlmException('Model zaman aşımı', isTimeout: true);
  }
}

void main() {
  final payload = utf8.encode('widget-test-model-bytes');
  final payloadSha = sha256.convert(payload).toString();
  final descriptor = ModelDescriptor(
    id: 'widget-test-qwen',
    displayName: 'Qwen2.5-0.5B-Instruct (INT8)',
    url: 'https://example.org/qwen.task',
    fileName: 'qwen.task',
    expectedBytes: payload.length,
    sha256: payloadSha,
    licenseId: 'Apache-2.0',
    licenseSummary: 'Apache License 2.0',
  );

  group('PromptScreen, ModelDownloadScreen & Settings Model Yönetimi (Faz 8)',
      () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('flowforge_prompt_ui_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets(
      'onay butonuna basılmadan hiçbir ağ isteği YAPILMAZ; onaylanınca indirir, ayrıca sihirbaz yedeği çalışır',
      (tester) async {
        final httpClient = _CountingHttpClient(payload: payload);
        final manager = ModelManager(
          descriptor: descriptor,
          modelsDirectoryProvider: () async => tempDir,
          httpClient: httpClient,
          freeDiskBytesCheck: (_) async => descriptor.requiredFreeBytes * 2,
        );
        addTearDown(manager.dispose);

        final container = ProviderContainer(
          overrides: [
            storageServiceProvider.overrideWithValue(InMemoryStorageService()),
            modelDescriptorProvider.overrideWithValue(descriptor),
            modelManagerProvider.overrideWithValue(manager),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const FlowForgeApp(),
          ),
        );
        await tester.pumpAndSettle();

        // Ana ekranda Yazarak Kur butonuna dokun
        await tester.tap(find.byKey(const Key('open_prompt_screen_button')));
        await tester.pumpAndSettle();
        expect(find.byType(PromptScreen), findsOneWidget);
        expect(httpClient.requestCount, 0);

        // Modeli İndir ekranını aç -> boyut ve Wi-Fi önerisi görünmeli, ama onaydan önce 0 ağ isteği!
        await tester.tap(find.byKey(const Key('open_model_download_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ModelDownloadScreen), findsOneWidget);
        expect(find.textContaining('Wi-Fi'), findsWidgets);
        expect(find.textContaining('Apache-2.0'), findsWidgets);
        expect(httpClient.requestCount, 0);

        // İndirmeden sihirbaza geçme düğmesi çalışmalı
        await tester.tap(find.byKey(const Key('skip_download_to_wizard_button')));
        await tester.pumpAndSettle();
        expect(find.byType(WizardScreen), findsOneWidget);
        expect(httpClient.requestCount, 0);
      },
    );

    testWidgets(
      'açık onay butonuna basıldığında model indirilir, doğrulanır ve Ayarlar ekranından onaylı silinebilir',
      (tester) async {
        final httpClient = _CountingHttpClient(payload: payload);
        final manager = ModelManager(
          descriptor: descriptor,
          modelsDirectoryProvider: () async => tempDir,
          httpClient: httpClient,
          freeDiskBytesCheck: (_) async => descriptor.requiredFreeBytes * 2,
        );
        addTearDown(manager.dispose);

        final container = ProviderContainer(
          overrides: [
            modelDescriptorProvider.overrideWithValue(descriptor),
            modelManagerProvider.overrideWithValue(manager),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: ModelDownloadScreen()),
          ),
        );
        await tester.pumpAndSettle();

        // Hâlâ 0 istek
        expect(httpClient.requestCount, 0);

        // Açık onay butonuna bas
        await tester.tap(find.byKey(const Key('confirm_model_download_button')));
        await tester.pumpAndSettle();

        expect(httpClient.requestCount, 1);
        expect(container.read(localModelStateProvider).isReady, isTrue);

        // Ayarlar ekranında yüklü görünmeli ve onaylı silinebilmeli
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: SettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('settings_delete_model_button')), findsOneWidget);
        await tester.tap(find.byKey(const Key('settings_delete_model_button')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_delete_model_dialog_button')),
        );
        await tester.pumpAndSettle();

        expect(container.read(localModelStateProvider).isReady, isFalse);
      },
    );

    testWidgets(
      'model hazırken Türkçe Senaryo A isteği PreviewScreen açar (otomatik dışa aktarma olmaz)',
      (tester) async {
        // Geçerli model dosyasını önceden hazırla
        File('${tempDir.path}/${descriptor.fileName}').writeAsBytesSync(payload);
        final manager = ModelManager(
          descriptor: descriptor,
          modelsDirectoryProvider: () async => tempDir,
        );
        addTearDown(manager.dispose);
        await manager.refreshStatus();

        final fakeLlm = FakeLlmClient(
          responses: const ['0', '0', '0', '1', '0'],
        );

        final container = ProviderContainer(
          overrides: [
            idGeneratorProvider.overrideWithValue(SequentialIdGenerator()),
            modelDescriptorProvider.overrideWithValue(descriptor),
            modelManagerProvider.overrideWithValue(manager),
            activeLlmClientProvider.overrideWithValue(fakeLlm),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PromptScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('prompt_input_field')),
          'Webhook gelince bir HTTP isteği gönder ve sonucu Telegram ile bildir.',
        );
        await tester.tap(find.byKey(const Key('generate_workflow_button')));
        await tester.pumpAndSettle();

        // Doğrudan PreviewScreen açılmalı ve 3 düğüm (webhook, httpRequest, telegram) oluşmalı
        expect(find.byType(PreviewScreen), findsOneWidget);
        final model = container.read(effectiveWorkflowProvider);
        expect(
          model.nodes.map((n) => n.templateKey).toList(),
          ['webhook', 'httpRequest', 'telegram'],
        );
      },
    );

    testWidgets(
      'LocalLlmException veya başarısız planlamada uygulama çökmez ve WizardScreen yedeğine geçer',
      (tester) async {
        File('${tempDir.path}/${descriptor.fileName}').writeAsBytesSync(payload);
        final manager = ModelManager(
          descriptor: descriptor,
          modelsDirectoryProvider: () async => tempDir,
        );
        addTearDown(manager.dispose);
        await manager.refreshStatus();

        final container = ProviderContainer(
          overrides: [
            modelDescriptorProvider.overrideWithValue(descriptor),
            modelManagerProvider.overrideWithValue(manager),
            activeLlmClientProvider.overrideWithValue(_ThrowingLlmClient()),
          ],
        );
        addTearDown(container.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: PromptScreen()),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('prompt_input_field')),
          'Webhook gelince Telegram mesajı at.',
        );
        await tester.tap(find.byKey(const Key('generate_workflow_button')));
        await tester.pumpAndSettle();

        expect(find.byType(WizardScreen), findsOneWidget);
      },
    );
  });
}
