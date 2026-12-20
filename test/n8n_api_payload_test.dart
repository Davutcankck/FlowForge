import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/export/n8n_api_payload.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'fixtures/answer_key_helper.dart';
import 'fixtures/scenarios.dart';

void main() {
  group('N8nApiPayload (SDD 15.2 / R-13)', () {
    test(
        'yalnızca name, nodes, connections, settings kök alanlarını içerir (active, pinData, meta çıkarılır)',
        () {
      final engine = FlowEngine(gen: SequentialIdGenerator());
      var state = engine.start();
      for (final label in scenarioIfBranch.answers) {
        state = engine.answer(
          state,
          answerKey(engine.availableOptions(state), label),
        );
      }

      const builder = N8nApiPayload();
      final map = builder.toMap(state.effectiveModel);

      expect(
        map.keys.toList(),
        ['name', 'nodes', 'connections', 'settings'],
      );
      expect(map.containsKey('active'), isFalse);
      expect(map.containsKey('pinData'), isFalse);
      expect(map.containsKey('meta'), isFalse);
      expect(map['settings'], {'executionOrder': 'v1'});

      final encoded = builder.encode(state.effectiveModel);
      expect(encoded.contains('\r'), isFalse);
      final decoded = jsonDecode(encoded) as Map<String, dynamic>;
      expect(decoded.keys.toSet(), {'name', 'nodes', 'connections', 'settings'});

      // IF main[0] / main[1] sırası korunmalı
      final connections = decoded['connections'] as Map<String, dynamic>;
      final ifMain =
          (connections['IF'] as Map<String, dynamic>)['main'] as List<dynamic>;
      expect(ifMain.length, 2);
      expect((ifMain[0] as List).single['node'], 'Google Sheets');
      expect((ifMain[1] as List).single['node'], 'Telegram');
    });

    test('respondToWebhook içeren akışta webhook responseMode kuralı korunur',
        () {
      final engine = FlowEngine(gen: SequentialIdGenerator());
      var state = engine.start();
      for (final label in [
        'trigger.webhook',
        'action.none',
        'cond.none',
        'out.respondToWebhook',
        'branch.end',
      ]) {
        state = engine.answer(
          state,
          answerKey(engine.availableOptions(state), label),
        );
      }

      final map = const N8nApiPayload().toMap(state.effectiveModel);
      final nodes = map['nodes'] as List<dynamic>;
      final webhook = nodes.first as Map<String, dynamic>;
      expect(
        (webhook['parameters'] as Map<String, dynamic>)['responseMode'],
        'responseNode',
      );
    });
  });
}
