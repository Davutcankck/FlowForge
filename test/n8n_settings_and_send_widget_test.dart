import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/features/export/export_summary_screen.dart';
import 'package:flowforge/features/export/n8n_api_controller.dart';
import 'package:flowforge/features/settings/settings_screen.dart';
import 'package:flowforge/features/wizard/flow_controller.dart';
import 'package:flowforge/services/n8n_api_service.dart';
import 'package:flowforge/services/secure_store.dart';
import 'fixtures/answer_key_helper.dart';
import 'fixtures/scenarios.dart';

class _StubHttpClient extends http.BaseClient {
  _StubHttpClient(this.handler);

  final Future<http.Response> Function(http.Request req) handler;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await handler(request as http.Request);
    return http.StreamedResponse(
      Stream<List<int>>.value(utf8.encode(res.body)),
      res.statusCode,
    );
  }
}

void main() {
  group('SettingsScreen n8n Bağlantısı & ExportSummaryScreen n8n Gönderimi (Faz 11)',
      () {
    testWidgets(
        'Ayarlar ekranında n8n URL ve API anahtarı SecureStore üzerinde kaydedilir ve temizlenir',
        (tester) async {
      final store = InMemorySecureStore();
      final container = ProviderContainer(
        overrides: [
          secureStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('settings_n8n_url_field')),
      );
      await tester.enterText(
        find.byKey(const Key('settings_n8n_url_field')),
        'https://n8n.example.test/api/v1',
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_n8n_api_key_field')),
      );
      await tester.enterText(
        find.byKey(const Key('settings_n8n_api_key_field')),
        'fake-ui-secret-key',
      );
      await tester.ensureVisible(
        find.byKey(const Key('settings_save_n8n_button')),
      );
      await tester.tap(find.byKey(const Key('settings_save_n8n_button')));
      await tester.pumpAndSettle();

      expect(await store.readBaseUrl(), 'https://n8n.example.test/api/v1');
      expect(await store.readApiKey(), 'fake-ui-secret-key');

      await tester.tap(find.byKey(const Key('settings_clear_n8n_button')));
      await tester.pumpAndSettle();
      expect(await store.readBaseUrl(), isNull);
      expect(await store.readApiKey(), isNull);
    });

    testWidgets(
        'ExportSummaryScreen n8n gönderimi başarıda workflow id ve credential hatırlatması gösterir',
        (tester) async {
      final store = InMemorySecureStore(
        initialBaseUrl: 'https://n8n.example.test/api/v1',
        initialApiKey: 'fake-ui-secret-key',
      );
      final apiService = N8nApiService(
        httpClient: _StubHttpClient(
          (_) async => http.Response('{"id": "wf-42"}', 201),
        ),
      );

      final container = ProviderContainer(
        overrides: [
          idGeneratorProvider.overrideWithValue(SequentialIdGenerator()),
          secureStoreProvider.overrideWithValue(store),
          n8nApiServiceProvider.overrideWithValue(apiService),
        ],
      );
      addTearDown(container.dispose);

      // Geçerli Senaryo A akışı oluştur (URL doldur ki uyarı çıkmasın)
      final notifier = container.read(flowControllerProvider.notifier);
      final engine = container.read(flowEngineProvider);
      notifier.startNewWorkflow();
      for (final label in scenarioLinear.answers) {
        final opts = engine.availableOptions(container.read(flowControllerProvider));
        notifier.answer(answerKey(opts, label));
      }
      final httpNode = container
          .read(effectiveWorkflowProvider)
          .nodes
          .firstWhere((n) => n.templateKey == 'httpRequest');
      notifier.updateNodeParams(httpNode.id, {'url': 'https://api.example.com'});

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: ExportSummaryScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('send_to_n8n_button')));
      await tester.tap(find.byKey(const Key('send_to_n8n_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('wf-42'), findsOneWidget);
      expect(find.textContaining('Gmail'), findsWidgets);
    });
  });
}
