import 'package:flutter_test/flutter_test.dart';

import 'package:flowforge/core/ai/eval_dataset.dart';
import 'package:flowforge/core/ai/eval_models.dart';
import 'package:flowforge/core/ai/param_extractor.dart';
import 'package:flowforge/core/catalog/node_catalog.dart';
import 'package:flowforge/core/export/validator.dart';
import 'package:flowforge/core/l10n/app_strings.dart';
import 'package:flowforge/core/models/id_generator.dart';
import 'package:flowforge/core/questions/flow_engine.dart';
import 'fixtures/answer_key_helper.dart';

void main() {
  group('nl_prompts_integrity_test — 100 İsteklik Veri Kümesi (Faz 10 b, e)', () {
    test('tam 100 örnek, 60 TR / 40 EN, 30 dev / 70 test ve benzersiz ID içerir',
        () {
      expect(nlEvalDataset.length, 100);

      final ids = nlEvalDataset.map((c) => c.id).toSet();
      expect(ids.length, 100);

      final trCount = nlEvalDataset.where((c) => c.lang == AppLang.tr).length;
      final enCount = nlEvalDataset.where((c) => c.lang == AppLang.en).length;
      expect(trCount, 60);
      expect(enCount, 40);

      final devCases =
          nlEvalDataset.where((c) => c.split == EvalSplit.dev).toList();
      final testCases =
          nlEvalDataset.where((c) => c.split == EvalSplit.test).toList();
      expect(devCases.length, 30);
      expect(testCases.length, 70);

      // Her iki bölünme içinde de 60/40 dil dengesi
      expect(devCases.where((c) => c.lang == AppLang.tr).length, 18);
      expect(devCases.where((c) => c.lang == AppLang.en).length, 12);
      expect(testCases.where((c) => c.lang == AppLang.tr).length, 42);
      expect(testCases.where((c) => c.lang == AppLang.en).length, 28);

      // Z4 (6) ve Z5 (6) dışında 88 katalog-içi örnek beklenen senaryoya sahip olmalı
      final withScenario =
          nlEvalDataset.where((c) => c.expectedAnswers != null).length;
      expect(withScenario, 88);

      for (final item in nlEvalDataset) {
        expect(item.prompt.trim(), isNotEmpty, reason: item.id);
      }
    });

    test(
        'beklenen cevap dizisi olan her örnek FlowEngine üzerinden geçerli ve Validator hatasız akış üretir',
        () {
      expect(nlEvalDataset, isNotEmpty);
      const validator = Validator();
      const extractor = ParamExtractor();

      for (final item in nlEvalDataset) {
        final answers = item.expectedAnswers;
        if (answers == null) {
          expect(
            item.hardExpectation,
            isNot(HardCaseExpectation.none),
            reason: '${item.id} zor örnek beklentisi taşımalı',
          );
          expect(item.expectedParams, isEmpty, reason: item.id);
          continue;
        }

        final engine = FlowEngine(gen: SequentialIdGenerator());
        var state = engine.start();

        for (final key in answers) {
          final options = engine.availableOptions(state);
          final idx = answerKey(options, key);
          state = engine.answer(state, idx);
        }

        expect(
          state.currentQuestionId,
          isNull,
          reason: '${item.id} akışı tamamlanmadı',
        );
        expect(state.activeBranch, isNull, reason: item.id);
        expect(state.branchStack, isEmpty, reason: item.id);

        final model = state.effectiveModel;
        final issues = validator.validate(model);
        expect(
          issues.hasErrors,
          isFalse,
          reason: '${item.id} Validator hatası üretti: $issues',
        );

        // Z2 olumsuzlama: yasaklı düğümler beklenen akışta olmamalı
        final producedKeys = model.nodes.map((n) => n.templateKey).toSet();
        for (final forbidden in item.forbiddenTemplateKeys) {
          expect(
            producedKeys.contains(forbidden),
            isFalse,
            reason: '${item.id} yasaklı "$forbidden" düğümünü içeriyor',
          );
        }

        // Beklenen her parametre NodeTemplate.paramKeys içinde ve prompt metninde grounded olmalı
        for (final entry in item.expectedParams.entries) {
          final templateKey = entry.key;
          expect(
            producedKeys.contains(templateKey),
            isTrue,
            reason: '${item.id}: "$templateKey" düğümü modelde yok',
          );
          final template = NodeCatalog.byKey(templateKey)!;
          for (final param in entry.value.entries) {
            expect(
              template.paramKeys.contains(param.key),
              isTrue,
              reason: '${item.id}: "${param.key}" izinli paramKeys dışında',
            );
            final rawJson = '{"${param.key}": "${param.value}"}';
            final checked = extractor.extractFromRaw(
              rawResponse: rawJson,
              templateKey: templateKey,
              userRequest: item.prompt,
            );
            expect(
              checked[param.key],
              param.value,
              reason:
                  '${item.id}: $templateKey.${param.key}="${param.value}" prompt içinde grounded değil',
            );
          }
        }
      }
    });
  });
}
