import '../l10n/app_strings.dart';
import '../questions/flow_engine.dart';
import '../questions/flow_state.dart';
import '../questions/question_flow.dart';
import 'llm_client.dart';
import 'prompt_builder.dart';
import 'response_parser.dart';

/// [FlowPlanner] çalışmasının sonuç durumu.
enum PlannerStatus {
  /// Akış tüm soruları tamamlayarak geçerli bir şekilde sonlandı.
  completed,

  /// Model cevabı ayrıştırılamadı, aralık dışı kaldı veya hata oluştu;
  /// akış kaldığı geçerli adımda sihirbaza bırakıldı (FR-17).
  fallbackToWizard,
}

/// [FlowPlanner.planStepByStep] çıktısı (değiştirilemez sonuç nesnesi).
class FlowPlanResult {
  FlowPlanResult({
    required this.state,
    required this.status,
    required List<String> selectedOptionKeys,
    required this.llmCallCount,
    required this.retryCount,
    this.failureReason,
  }) : selectedOptionKeys = List.unmodifiable(selectedOptionKeys);

  final FlowState state;
  final PlannerStatus status;
  final List<String> selectedOptionKeys;
  final int llmCallCount;
  final int retryCount;
  final String? failureReason;

  bool get isComplete =>
      status == PlannerStatus.completed && state.currentQuestionId == null;
}

/// Doğal dil isteğini [FlowEngine.availableOptions] üzerinden adım adım
/// seçimlere çeviren saf Dart planlayıcı (SDD 14.1–14.4).
class FlowPlanner {
  FlowPlanner({
    required this.engine,
    required this.client,
    this.promptBuilder = const PromptBuilder(),
    this.responseParser = const ResponseParser(),
    this.lang = AppLang.tr,
    this.maxAttemptsPerQuestion = 3,
    this.maxSteps = 40,
  }) {
    if (maxAttemptsPerQuestion < 1) {
      throw ArgumentError.value(
        maxAttemptsPerQuestion,
        'maxAttemptsPerQuestion',
        'En az 1 olmalıdır.',
      );
    }
    if (maxSteps < 1) {
      throw ArgumentError.value(
        maxSteps,
        'maxSteps',
        'En az 1 olmalıdır.',
      );
    }
  }

  final FlowEngine engine;
  final LlmClient client;
  final PromptBuilder promptBuilder;
  final ResponseParser responseParser;
  final AppLang lang;
  final int maxAttemptsPerQuestion;
  final int maxSteps;

  /// Kullanıcı isteğini adım adım modda planlar.
  ///
  /// Model hiçbir noktada [FlowState] veya [WorkflowModel]'i doğrudan değiştirmez;
  /// yalnızca [FlowEngine.availableOptions] içinden doğrulanan bir seçenek indeksi
  /// üretir ve bu seçim [FlowEngine.answer] ile uygulanır (FR-14, NFR-08).
  Future<FlowPlanResult> planStepByStep(
    String userRequest, {
    FlowState? initialState,
  }) async {
    var state = initialState ?? engine.start();

    if (userRequest.trim().isEmpty) {
      return FlowPlanResult(
        state: state,
        status: PlannerStatus.fallbackToWizard,
        selectedOptionKeys: const [],
        llmCallCount: 0,
        retryCount: 0,
        failureReason: 'Kullanıcı isteği boş.',
      );
    }

    final selectedOptionKeys = <String>[];
    final selectedOptionLabels = <String>[];
    var llmCallCount = 0;
    var retryCount = 0;
    var stepCount = 0;

    while (state.currentQuestionId != null) {
      if (stepCount >= maxSteps) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: 'Maksimum adım sınırı ($maxSteps) aşıldı.',
        );
      }

      final qId = state.currentQuestionId!;
      final question = QuestionFlow.byId(qId);
      final options = engine.availableOptions(state);

      if (question == null || options.isEmpty) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: 'Soru veya geçerli seçenek bulunamadı: $qId',
        );
      }

      final questionText = AppStrings.lookup(question.textKey, lang);
      final optionLabels = [
        for (final option in options) AppStrings.lookup(option.labelKey, lang),
      ];

      final prompt = promptBuilder.buildStepPrompt(
        userRequest: userRequest,
        selectedLabels: selectedOptionLabels,
        questionText: questionText,
        optionLabels: optionLabels,
        lang: lang,
      );

      int? chosenIndex;
      String? lastFailure;

      for (var attempt = 0; attempt < maxAttemptsPerQuestion; attempt++) {
        llmCallCount++;
        try {
          final raw = await client.complete(prompt);
          chosenIndex = responseParser.parseOptionIndex(
            raw,
            optionCount: options.length,
          );
          if (chosenIndex != null) {
            break;
          }
          retryCount++;
          lastFailure = 'Geçersiz veya aralık dışı model cevabı: "$raw"';
        } catch (error) {
          retryCount++;
          lastFailure = 'Model çağrısı hatası: $error';
        }
      }

      if (chosenIndex == null) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: lastFailure ?? 'Geçerli seçim alınamadı.',
        );
      }

      final chosenOption = options[chosenIndex];
      selectedOptionKeys.add(chosenOption.labelKey);
      selectedOptionLabels.add(optionLabels[chosenIndex]);
      state = engine.answer(state, chosenIndex);
      stepCount++;
    }

    return FlowPlanResult(
      state: state,
      status: PlannerStatus.completed,
      selectedOptionKeys: selectedOptionKeys,
      llmCallCount: llmCallCount,
      retryCount: retryCount,
    );
  }
}
