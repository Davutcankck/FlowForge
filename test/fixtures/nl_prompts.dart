import 'package:flowforge/core/l10n/app_strings.dart';

import 'scenarios.dart';

export 'package:flowforge/core/ai/eval_dataset.dart';
export 'package:flowforge/core/ai/eval_models.dart';

/// Doğal dil isteği ile beklenen [Scenario] ve çıkarılacak parametre eşlemesi (SDD 14.7).
class NlPromptCase {
  const NlPromptCase({
    required this.id,
    required this.lang,
    required this.prompt,
    required this.expectedScenario,
    this.expectedParams = const {},
  });

  final String id;
  final AppLang lang;
  final String prompt;
  final Scenario expectedScenario;

  /// Node şablon anahtarı -> beklenen parametre anahtar/değerleri (Faz 9/10 ölçümü için).
  final Map<String, Map<String, dynamic>> expectedParams;
}

/// Faz 7 temel Türkçe ve İngilizce doğal dil test fikstürleri
/// (Faz 10'da 50-100 örneğe genişletilecektir).
const List<NlPromptCase> nlPromptFixtures = [
  NlPromptCase(
    id: 'nl-tr-linear-01',
    lang: AppLang.tr,
    prompt:
        'Webhook gelince bir HTTP isteği gönder ve sonucu Telegram ile bildir.',
    expectedScenario: scenarioLinear,
  ),
  NlPromptCase(
    id: 'nl-en-linear-01',
    lang: AppLang.en,
    prompt:
        'When a webhook arrives, send an HTTP request and notify via Telegram.',
    expectedScenario: scenarioLinear,
  ),
  NlPromptCase(
    id: 'nl-tr-if-01',
    lang: AppLang.tr,
    prompt:
        'Webhook gelince bir HTTP isteği at; koşul doğruysa Google Sheets\'e yaz, değilse Telegram\'dan haber ver.',
    expectedScenario: scenarioIfBranch,
  ),
  NlPromptCase(
    id: 'nl-en-if-01',
    lang: AppLang.en,
    prompt:
        'On webhook trigger, make an HTTP request; if true save to Google Sheets, otherwise notify on Telegram.',
    expectedScenario: scenarioIfBranch,
  ),
];
