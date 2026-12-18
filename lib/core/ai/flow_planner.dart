import '../catalog/node_catalog.dart';
import '../export/validator.dart';
import '../l10n/app_strings.dart';
import '../models/workflow_model.dart';
import '../questions/flow_engine.dart';
import '../questions/flow_state.dart';
import '../questions/question_flow.dart';
import 'llm_client.dart';
import 'param_extractor.dart';
import 'prompt_builder.dart';
import 'response_parser.dart';

/// [FlowPlanner] çalışma modu (SDD 14.3).
enum PlannerMode {
  stepByStep,
  oneShot,
}

/// Planlama işlemini dışarıdan iptal etmek için kullanılan belirteç.
class PlanningCancellationToken {
  bool _isCancelled = false;
  final List<void Function()> _listeners = <void Function()>[];

  bool get isCancelled => _isCancelled;

  void addListener(void Function() listener) {
    if (_isCancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }

  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    for (final cb in List<void Function()>.of(_listeners)) {
      cb();
    }
  }
}

/// Planlama sırasında arayüze bildirilen anlık ilerleme durumu.
class PlanningProgress {
  const PlanningProgress({
    required this.completedSteps,
    this.currentQuestionId,
    this.isExtractingParams = false,
    this.repairRound = 0,
  });

  final int completedSteps;
  final String? currentQuestionId;
  final bool isExtractingParams;
  final int repairRound;
}

/// [FlowPlanner] çalışmasının sonuç durumu.
enum PlannerStatus {
  /// Akış tüm soruları tamamlayarak geçerli bir şekilde sonlandı.
  completed,

  /// Model cevabı ayrıştırılamadı, aralık dışı kaldı veya hata oluştu;
  /// akış kaldığı geçerli adımda sihirbaza bırakıldı (FR-17).
  fallbackToWizard,

  /// Kullanıcı planlamayı açıkça iptal etti.
  cancelled,
}

/// [FlowPlanner] çıktısı (değiştirilemez sonuç nesnesi).
class FlowPlanResult {
  FlowPlanResult({
    required this.state,
    required this.status,
    required List<String> selectedOptionKeys,
    required this.llmCallCount,
    required this.retryCount,
    this.failureReason,
    this.modeUsed = PlannerMode.stepByStep,
    this.fellBackToStepByStep = false,
    this.appliedOneShotSteps = 0,
    this.repairCount = 0,
    this.groundingDroppedCount = 0,
    List<ValidationIssue> validationIssues = const <ValidationIssue>[],
    Map<String, Map<String, dynamic>> extractedParamsByNodeId =
        const <String, Map<String, dynamic>>{},
  })  : selectedOptionKeys = List.unmodifiable(selectedOptionKeys),
        validationIssues = List.unmodifiable(validationIssues),
        extractedParamsByNodeId = Map.unmodifiable({
          for (final entry in extractedParamsByNodeId.entries)
            entry.key: Map<String, dynamic>.unmodifiable(entry.value),
        });

  final FlowState state;
  final PlannerStatus status;
  final List<String> selectedOptionKeys;
  final int llmCallCount;
  final int retryCount;
  final String? failureReason;
  final PlannerMode modeUsed;
  final bool fellBackToStepByStep;
  final int appliedOneShotSteps;
  final int repairCount;
  final int groundingDroppedCount;
  final List<ValidationIssue> validationIssues;
  final Map<String, Map<String, dynamic>> extractedParamsByNodeId;

  bool get isComplete =>
      status == PlannerStatus.completed && state.currentQuestionId == null;
}

class _StepLoopOutcome {
  const _StepLoopOutcome({
    required this.state,
    required this.status,
    required this.selectedOptionKeys,
    required this.selectedOptionLabels,
    required this.llmCallCount,
    required this.retryCount,
    this.failureReason,
  });

  final FlowState state;
  final PlannerStatus status;
  final List<String> selectedOptionKeys;
  final List<String> selectedOptionLabels;
  final int llmCallCount;
  final int retryCount;
  final String? failureReason;
}

/// Doğal dil isteğini [FlowEngine.availableOptions] üzerinden adım adım veya
/// tek seferde seçimlere çeviren, parametre çıkaran ve onarım turu yürüten
/// saf Dart planlayıcı (SDD 14.1–14.6).
class FlowPlanner {
  FlowPlanner({
    required this.engine,
    required this.client,
    this.promptBuilder = const PromptBuilder(),
    this.responseParser = const ResponseParser(),
    this.paramExtractor = const ParamExtractor(),
    this.validator = const Validator(),
    this.lang = AppLang.tr,
    this.maxAttemptsPerQuestion = 3,
    this.maxSteps = 40,
    this.extractParameters = false,
    this.maxRepairRounds = 2,
    this.maxOneShotSteps = 20,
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
    if (maxRepairRounds < 0) {
      throw ArgumentError.value(
        maxRepairRounds,
        'maxRepairRounds',
        'Negatif olamaz.',
      );
    }
    if (maxOneShotSteps < 1) {
      throw ArgumentError.value(
        maxOneShotSteps,
        'maxOneShotSteps',
        'En az 1 olmalıdır.',
      );
    }
  }

  final FlowEngine engine;
  final LlmClient client;
  final PromptBuilder promptBuilder;
  final ResponseParser responseParser;
  final ParamExtractor paramExtractor;
  final Validator validator;
  final AppLang lang;
  final int maxAttemptsPerQuestion;
  final int maxSteps;
  final bool extractParameters;
  final int maxRepairRounds;
  final int maxOneShotSteps;

  /// Seçilen [mode] ile planlamayı çalıştırır.
  Future<FlowPlanResult> plan(
    String userRequest, {
    PlannerMode mode = PlannerMode.stepByStep,
    FlowState? initialState,
    bool? extractParameters,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) {
    return switch (mode) {
      PlannerMode.stepByStep => planStepByStep(
          userRequest,
          initialState: initialState,
          extractParameters: extractParameters,
          cancellationToken: cancellationToken,
          onProgress: onProgress,
        ),
      PlannerMode.oneShot => planOneShot(
          userRequest,
          initialState: initialState,
          extractParameters: extractParameters,
          cancellationToken: cancellationToken,
          onProgress: onProgress,
        ),
    };
  }

  /// Kullanıcı isteğini adım adım modda planlar (SDD 14.3).
  Future<FlowPlanResult> planStepByStep(
    String userRequest, {
    FlowState? initialState,
    bool? extractParameters,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) async {
    final startState = initialState ?? engine.start();
    final shouldExtract = extractParameters ?? this.extractParameters;

    if (userRequest.trim().isEmpty) {
      return FlowPlanResult(
        state: startState,
        status: PlannerStatus.fallbackToWizard,
        selectedOptionKeys: const <String>[],
        llmCallCount: 0,
        retryCount: 0,
        modeUsed: PlannerMode.stepByStep,
        failureReason: 'Kullanıcı isteği boş.',
      );
    }

    if (cancellationToken?.isCancelled ?? false) {
      return FlowPlanResult(
        state: startState,
        status: PlannerStatus.cancelled,
        selectedOptionKeys: const <String>[],
        llmCallCount: 0,
        retryCount: 0,
        modeUsed: PlannerMode.stepByStep,
        failureReason: 'Planlama iptal edildi.',
      );
    }

    final stepOutcome = await _runStepLoop(
      userRequest: userRequest,
      initialState: startState,
      initialKeys: const <String>[],
      initialLabels: const <String>[],
      initialLlmCalls: 0,
      initialRetries: 0,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );

    if (stepOutcome.status != PlannerStatus.completed) {
      return FlowPlanResult(
        state: stepOutcome.state,
        status: stepOutcome.status,
        selectedOptionKeys: stepOutcome.selectedOptionKeys,
        llmCallCount: stepOutcome.llmCallCount,
        retryCount: stepOutcome.retryCount,
        modeUsed: PlannerMode.stepByStep,
        failureReason: stepOutcome.failureReason,
      );
    }

    return _finalizeParametersAndRepair(
      userRequest: userRequest,
      completedState: stepOutcome.state,
      selectedKeys: stepOutcome.selectedOptionKeys,
      llmCallsSoFar: stepOutcome.llmCallCount,
      retriesSoFar: stepOutcome.retryCount,
      shouldExtract: shouldExtract,
      modeUsed: PlannerMode.stepByStep,
      fellBackToStepByStep: false,
      appliedOneShotSteps: 0,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  /// Kullanıcı isteğini tek seferde `labelKey` dizisi modunda planlar (SDD 14.3).
  ///
  /// - En fazla [maxOneShotSteps] (`20`) adım uygular (Faz 9 Madde f).
  /// - İlk geçersiz/kapalı adımda, erken biten listede veya 20 adım sınırında
  ///   uygulanmış geçerli önek korunarak kalan kısım adım adım moda devredilir.
  Future<FlowPlanResult> planOneShot(
    String userRequest, {
    FlowState? initialState,
    bool? extractParameters,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) async {
    var state = initialState ?? engine.start();
    final shouldExtract = extractParameters ?? this.extractParameters;

    if (userRequest.trim().isEmpty) {
      return FlowPlanResult(
        state: state,
        status: PlannerStatus.fallbackToWizard,
        selectedOptionKeys: const <String>[],
        llmCallCount: 0,
        retryCount: 0,
        modeUsed: PlannerMode.oneShot,
        failureReason: 'Kullanıcı isteği boş.',
      );
    }

    if (cancellationToken?.isCancelled ?? false) {
      return FlowPlanResult(
        state: state,
        status: PlannerStatus.cancelled,
        selectedOptionKeys: const <String>[],
        llmCallCount: 0,
        retryCount: 0,
        modeUsed: PlannerMode.oneShot,
        failureReason: 'Planlama iptal edildi.',
      );
    }

    final validLabelKeys = _collectAllValidLabelKeys();
    final oneShotPrompt = promptBuilder.buildOneShotPrompt(
      userRequest: userRequest,
      validLabelKeys: validLabelKeys,
      lang: lang,
    );

    onProgress?.call(
      PlanningProgress(
        completedSteps: 0,
        currentQuestionId: state.currentQuestionId,
      ),
    );

    var llmCallCount = 1;
    List<String> candidateKeys = const <String>[];
    var fellBackToStepByStep = false;

    try {
      final raw = await client.complete(oneShotPrompt, maxTokens: 128);
      if (cancellationToken?.isCancelled ?? false) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: const <String>[],
          llmCallCount: llmCallCount,
          retryCount: 0,
          modeUsed: PlannerMode.oneShot,
          failureReason: 'Planlama iptal edildi.',
        );
      }
      candidateKeys = responseParser.parseOneShotKeys(raw);
    } catch (_) {
      if (cancellationToken?.isCancelled ?? false) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: const <String>[],
          llmCallCount: llmCallCount,
          retryCount: 0,
          modeUsed: PlannerMode.oneShot,
          failureReason: 'Planlama iptal edildi.',
        );
      }
      fellBackToStepByStep = true;
    }

    final selectedKeys = <String>[];
    final selectedLabels = <String>[];
    var appliedOneShotSteps = 0;

    if (candidateKeys.isEmpty && state.currentQuestionId != null) {
      fellBackToStepByStep = true;
    }

    for (final key in candidateKeys) {
      if (state.currentQuestionId == null) {
        break;
      }
      if (appliedOneShotSteps >= maxOneShotSteps) {
        fellBackToStepByStep = true;
        break;
      }

      final options = engine.availableOptions(state);
      final idx = options.indexWhere((o) => o.labelKey == key);
      if (idx == -1) {
        fellBackToStepByStep = true;
        break;
      }

      selectedKeys.add(key);
      selectedLabels.add(AppStrings.lookup(key, lang));
      state = engine.answer(state, idx);
      appliedOneShotSteps++;

      onProgress?.call(
        PlanningProgress(
          completedSteps: appliedOneShotSteps,
          currentQuestionId: state.currentQuestionId,
        ),
      );
    }

    if (state.currentQuestionId != null) {
      fellBackToStepByStep = true;
      final remainingOutcome = await _runStepLoop(
        userRequest: userRequest,
        initialState: state,
        initialKeys: selectedKeys,
        initialLabels: selectedLabels,
        initialLlmCalls: llmCallCount,
        initialRetries: 0,
        initialStepOffset: appliedOneShotSteps,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );

      if (remainingOutcome.status != PlannerStatus.completed) {
        return FlowPlanResult(
          state: remainingOutcome.state,
          status: remainingOutcome.status,
          selectedOptionKeys: remainingOutcome.selectedOptionKeys,
          llmCallCount: remainingOutcome.llmCallCount,
          retryCount: remainingOutcome.retryCount,
          modeUsed: PlannerMode.oneShot,
          fellBackToStepByStep: true,
          appliedOneShotSteps: appliedOneShotSteps,
          failureReason: remainingOutcome.failureReason,
        );
      }

      state = remainingOutcome.state;
      llmCallCount = remainingOutcome.llmCallCount;
      return _finalizeParametersAndRepair(
        userRequest: userRequest,
        completedState: state,
        selectedKeys: remainingOutcome.selectedOptionKeys,
        llmCallsSoFar: llmCallCount,
        retriesSoFar: remainingOutcome.retryCount,
        shouldExtract: shouldExtract,
        modeUsed: PlannerMode.oneShot,
        fellBackToStepByStep: true,
        appliedOneShotSteps: appliedOneShotSteps,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
    }

    return _finalizeParametersAndRepair(
      userRequest: userRequest,
      completedState: state,
      selectedKeys: selectedKeys,
      llmCallsSoFar: llmCallCount,
      retriesSoFar: 0,
      shouldExtract: shouldExtract,
      modeUsed: PlannerMode.oneShot,
      fellBackToStepByStep: fellBackToStepByStep,
      appliedOneShotSteps: appliedOneShotSteps,
      cancellationToken: cancellationToken,
      onProgress: onProgress,
    );
  }

  Future<_StepLoopOutcome> _runStepLoop({
    required String userRequest,
    required FlowState initialState,
    required List<String> initialKeys,
    required List<String> initialLabels,
    required int initialLlmCalls,
    required int initialRetries,
    int initialStepOffset = 0,
    List<ValidationIssue>? repairErrors,
    String? previousFlowSummary,
    int repairRound = 0,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) async {
    var state = initialState;
    final selectedOptionKeys = List<String>.of(initialKeys);
    final selectedOptionLabels = List<String>.of(initialLabels);
    var llmCallCount = initialLlmCalls;
    var retryCount = initialRetries;
    var stepCount = initialStepOffset;

    while (state.currentQuestionId != null) {
      if (cancellationToken?.isCancelled ?? false) {
        return _StepLoopOutcome(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: selectedOptionKeys,
          selectedOptionLabels: selectedOptionLabels,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: 'Planlama iptal edildi.',
        );
      }

      if (stepCount >= maxSteps) {
        return _StepLoopOutcome(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          selectedOptionLabels: selectedOptionLabels,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: 'Maksimum adım sınırı ($maxSteps) aşıldı.',
        );
      }

      final qId = state.currentQuestionId!;
      final question = QuestionFlow.byId(qId);
      final options = engine.availableOptions(state);

      if (question == null || options.isEmpty) {
        return _StepLoopOutcome(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          selectedOptionLabels: selectedOptionLabels,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          failureReason: 'Soru veya geçerli seçenek bulunamadı: $qId',
        );
      }

      onProgress?.call(
        PlanningProgress(
          completedSteps: stepCount,
          currentQuestionId: qId,
          repairRound: repairRound,
        ),
      );

      final questionText = AppStrings.lookup(question.textKey, lang);
      final optionLabels = [
        for (final option in options) AppStrings.lookup(option.labelKey, lang),
      ];

      final prompt = (repairErrors != null &&
              repairErrors.isNotEmpty &&
              previousFlowSummary != null)
          ? promptBuilder.buildRepairStepPrompt(
              userRequest: userRequest,
              selectedLabels: selectedOptionLabels,
              questionText: questionText,
              optionLabels: optionLabels,
              errors: repairErrors,
              previousFlowSummary: previousFlowSummary,
              lang: lang,
            )
          : promptBuilder.buildStepPrompt(
              userRequest: userRequest,
              selectedLabels: selectedOptionLabels,
              questionText: questionText,
              optionLabels: optionLabels,
              lang: lang,
            );

      int? chosenIndex;
      String? lastFailure;

      for (var attempt = 0; attempt < maxAttemptsPerQuestion; attempt++) {
        if (cancellationToken?.isCancelled ?? false) {
          return _StepLoopOutcome(
            state: state,
            status: PlannerStatus.cancelled,
            selectedOptionKeys: selectedOptionKeys,
            selectedOptionLabels: selectedOptionLabels,
            llmCallCount: llmCallCount,
            retryCount: retryCount,
            failureReason: 'Planlama iptal edildi.',
          );
        }

        llmCallCount++;
        try {
          final raw = await client.complete(prompt);
          if (cancellationToken?.isCancelled ?? false) {
            return _StepLoopOutcome(
              state: state,
              status: PlannerStatus.cancelled,
              selectedOptionKeys: selectedOptionKeys,
              selectedOptionLabels: selectedOptionLabels,
              llmCallCount: llmCallCount,
              retryCount: retryCount,
              failureReason: 'Planlama iptal edildi.',
            );
          }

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
          if (cancellationToken?.isCancelled ?? false) {
            return _StepLoopOutcome(
              state: state,
              status: PlannerStatus.cancelled,
              selectedOptionKeys: selectedOptionKeys,
              selectedOptionLabels: selectedOptionLabels,
              llmCallCount: llmCallCount,
              retryCount: retryCount,
              failureReason: 'Planlama iptal edildi.',
            );
          }
          retryCount++;
          lastFailure = 'Model çağrısı hatası: $error';
        }
      }

      if (chosenIndex == null) {
        return _StepLoopOutcome(
          state: state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: selectedOptionKeys,
          selectedOptionLabels: selectedOptionLabels,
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

    return _StepLoopOutcome(
      state: state,
      status: PlannerStatus.completed,
      selectedOptionKeys: selectedOptionKeys,
      selectedOptionLabels: selectedOptionLabels,
      llmCallCount: llmCallCount,
      retryCount: retryCount,
    );
  }

  Future<FlowPlanResult> _finalizeParametersAndRepair({
    required String userRequest,
    required FlowState completedState,
    required List<String> selectedKeys,
    required int llmCallsSoFar,
    required int retriesSoFar,
    required bool shouldExtract,
    required PlannerMode modeUsed,
    required bool fellBackToStepByStep,
    required int appliedOneShotSteps,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) async {
    var state = completedState;
    var currentKeys = List<String>.of(selectedKeys);
    var llmCallCount = llmCallsSoFar;
    var retryCount = retriesSoFar;
    var repairCount = 0;
    var groundingDroppedCount = 0;
    final extractedParamsByNodeId = <String, Map<String, dynamic>>{};

    // 1. İlk parametre çıkarma geçişi (FR-15)
    if (shouldExtract) {
      final passResult = await _extractParamsForNodes(
        state: state,
        userRequest: userRequest,
        extractedByNodeId: extractedParamsByNodeId,
        completedSteps: currentKeys.length,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );
      if (passResult.cancelled) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: currentKeys,
          llmCallCount: llmCallCount + passResult.llmCalls,
          retryCount: retryCount,
          modeUsed: modeUsed,
          fellBackToStepByStep: fellBackToStepByStep,
          appliedOneShotSteps: appliedOneShotSteps,
          groundingDroppedCount:
              groundingDroppedCount + passResult.groundingDropped,
          failureReason: 'Planlama iptal edildi.',
        );
      }
      state = passResult.state;
      llmCallCount += passResult.llmCalls;
      groundingDroppedCount += passResult.groundingDropped;
    }

    var issues = validator.validate(state.effectiveModel);

    // 2. Birincil onarım hedefi: V-04 (zorunlu parametre boş) için sıkı yeniden çıkarma (Faz 9 Madde a)
    if (shouldExtract && repairCount < maxRepairRounds) {
      final v04NodeIds = <String>{
        for (final issue in issues)
          if (issue.code == 'V-04' && issue.nodeId != null) issue.nodeId!,
      };

      if (v04NodeIds.isNotEmpty) {
        repairCount++;
        onProgress?.call(
          PlanningProgress(
            completedSteps: currentKeys.length,
            isExtractingParams: true,
            repairRound: repairCount,
          ),
        );

        for (final nodeId in v04NodeIds) {
          if (cancellationToken?.isCancelled ?? false) {
            return FlowPlanResult(
              state: state,
              status: PlannerStatus.cancelled,
              selectedOptionKeys: currentKeys,
              llmCallCount: llmCallCount,
              retryCount: retryCount,
              modeUsed: modeUsed,
              fellBackToStepByStep: fellBackToStepByStep,
              appliedOneShotSteps: appliedOneShotSteps,
              repairCount: repairCount,
              failureReason: 'Planlama iptal edildi.',
            );
          }

          final effectiveNode = state.effectiveModel.nodeById(nodeId);
          if (effectiveNode == null) continue;
          final template = NodeCatalog.byKey(effectiveNode.templateKey);
          if (template == null) continue;

          final missingAllowed = <String>[
            for (final reqKey in template.requiredParameters)
              if (template.paramKeys.contains(reqKey) &&
                  _isParamMissing(effectiveNode.parameters[reqKey]))
                reqKey,
          ];
          if (missingAllowed.isEmpty) continue;

          final retryExtract = await paramExtractor.extractForTemplateWithReport(
            client: client,
            templateKey: effectiveNode.templateKey,
            userRequest: userRequest,
            lang: lang,
            strictRetry: true,
            restrictToKeys: missingAllowed,
          );
          if (retryExtract.calledLlm) {
            llmCallCount++;
          }
          groundingDroppedCount += retryExtract.droppedByGroundingKeys.length;
          if (retryExtract.params.isNotEmpty) {
            state =
                engine.updateParams(state, effectiveNode.id, retryExtract.params);
            extractedParamsByNodeId[effectiveNode.id] = {
              ...?extractedParamsByNodeId[effectiveNode.id],
              ...retryExtract.params,
            };
          }
        }

        issues = validator.validate(state.effectiveModel);
      }
    }

    // 3. Savunma amaçlı ValidationSeverity.error onarım döngüsü (en fazla maxRepairRounds = 2 tur — FR-16, Faz 9 Madde a)
    var errors =
        issues.where((i) => i.severity == ValidationSeverity.error).toList();

    while (errors.isNotEmpty && repairCount < maxRepairRounds) {
      if (cancellationToken?.isCancelled ?? false) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: currentKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          modeUsed: modeUsed,
          fellBackToStepByStep: fellBackToStepByStep,
          appliedOneShotSteps: appliedOneShotSteps,
          repairCount: repairCount,
          validationIssues: issues,
          failureReason: 'Planlama iptal edildi.',
        );
      }

      repairCount++;
      final summary = _summarizeModel(state.effectiveModel);

      final repairOutcome = await _runStepLoop(
        userRequest: userRequest,
        initialState: engine.start(),
        initialKeys: const <String>[],
        initialLabels: const <String>[],
        initialLlmCalls: llmCallCount,
        initialRetries: retryCount,
        repairErrors: errors,
        previousFlowSummary: summary,
        repairRound: repairCount,
        cancellationToken: cancellationToken,
        onProgress: onProgress,
      );

      llmCallCount = repairOutcome.llmCallCount;
      retryCount = repairOutcome.retryCount;

      if (repairOutcome.status == PlannerStatus.cancelled) {
        return FlowPlanResult(
          state: state,
          status: PlannerStatus.cancelled,
          selectedOptionKeys: currentKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          modeUsed: modeUsed,
          fellBackToStepByStep: fellBackToStepByStep,
          appliedOneShotSteps: appliedOneShotSteps,
          repairCount: repairCount,
          validationIssues: issues,
          failureReason: 'Planlama iptal edildi.',
        );
      }

      if (repairOutcome.status != PlannerStatus.completed) {
        return FlowPlanResult(
          state: repairOutcome.state,
          status: PlannerStatus.fallbackToWizard,
          selectedOptionKeys: repairOutcome.selectedOptionKeys,
          llmCallCount: llmCallCount,
          retryCount: retryCount,
          modeUsed: modeUsed,
          fellBackToStepByStep: fellBackToStepByStep,
          appliedOneShotSteps: appliedOneShotSteps,
          repairCount: repairCount,
          validationIssues: issues,
          failureReason: repairOutcome.failureReason,
        );
      }

      state = repairOutcome.state;
      currentKeys = repairOutcome.selectedOptionKeys;

      if (shouldExtract) {
        final passResult = await _extractParamsForNodes(
          state: state,
          userRequest: userRequest,
          extractedByNodeId: extractedParamsByNodeId,
          completedSteps: currentKeys.length,
          cancellationToken: cancellationToken,
          onProgress: onProgress,
        );
        if (passResult.cancelled) {
          return FlowPlanResult(
            state: state,
            status: PlannerStatus.cancelled,
            selectedOptionKeys: currentKeys,
            llmCallCount: llmCallCount + passResult.llmCalls,
            retryCount: retryCount,
            modeUsed: modeUsed,
            fellBackToStepByStep: fellBackToStepByStep,
            appliedOneShotSteps: appliedOneShotSteps,
            repairCount: repairCount,
            failureReason: 'Planlama iptal edildi.',
          );
        }
        state = passResult.state;
        llmCallCount += passResult.llmCalls;
        groundingDroppedCount += passResult.groundingDropped;
      }

      issues = validator.validate(state.effectiveModel);
      errors =
          issues.where((i) => i.severity == ValidationSeverity.error).toList();
    }

    if (errors.isNotEmpty) {
      return FlowPlanResult(
        state: state,
        status: PlannerStatus.fallbackToWizard,
        selectedOptionKeys: currentKeys,
        llmCallCount: llmCallCount,
        retryCount: retryCount,
        modeUsed: modeUsed,
        fellBackToStepByStep: fellBackToStepByStep,
        appliedOneShotSteps: appliedOneShotSteps,
        repairCount: repairCount,
        groundingDroppedCount: groundingDroppedCount,
        validationIssues: issues,
        extractedParamsByNodeId: extractedParamsByNodeId,
        failureReason:
            'Doğrulama hatası (${errors.first.code}) $repairCount onarım turunda giderilemedi.',
      );
    }

    return FlowPlanResult(
      state: state,
      status: PlannerStatus.completed,
      selectedOptionKeys: currentKeys,
      llmCallCount: llmCallCount,
      retryCount: retryCount,
      modeUsed: modeUsed,
      fellBackToStepByStep: fellBackToStepByStep,
      appliedOneShotSteps: appliedOneShotSteps,
      repairCount: repairCount,
      groundingDroppedCount: groundingDroppedCount,
      validationIssues: issues,
      extractedParamsByNodeId: extractedParamsByNodeId,
    );
  }

  Future<({FlowState state, int llmCalls, int groundingDropped, bool cancelled})>
      _extractParamsForNodes({
    required FlowState state,
    required String userRequest,
    required Map<String, Map<String, dynamic>> extractedByNodeId,
    required int completedSteps,
    PlanningCancellationToken? cancellationToken,
    void Function(PlanningProgress progress)? onProgress,
  }) async {
    var currentState = state;
    var calls = 0;
    var groundingDropped = 0;

    for (final node in currentState.model.nodes) {
      final allowed = paramExtractor.allowedKeysForTemplate(node.templateKey);
      if (allowed.isEmpty) continue;

      if (cancellationToken?.isCancelled ?? false) {
        return (
          state: currentState,
          llmCalls: calls,
          groundingDropped: groundingDropped,
          cancelled: true,
        );
      }

      onProgress?.call(
        PlanningProgress(
          completedSteps: completedSteps,
          isExtractingParams: true,
        ),
      );

      final res = await paramExtractor.extractForTemplateWithReport(
        client: client,
        templateKey: node.templateKey,
        userRequest: userRequest,
        lang: lang,
      );
      if (res.calledLlm) {
        calls++;
      }
      groundingDropped += res.droppedByGroundingKeys.length;
      if (cancellationToken?.isCancelled ?? false) {
        return (
          state: currentState,
          llmCalls: calls,
          groundingDropped: groundingDropped,
          cancelled: true,
        );
      }

      if (res.params.isNotEmpty) {
        currentState = engine.updateParams(currentState, node.id, res.params);
        extractedByNodeId[node.id] = res.params;
      }
    }

    return (
      state: currentState,
      llmCalls: calls,
      groundingDropped: groundingDropped,
      cancelled: false,
    );
  }

  bool _isParamMissing(Object? val) {
    return val == null || (val is String && val.trim().isEmpty);
  }

  String _summarizeModel(WorkflowModel model) {
    if (model.nodes.isEmpty) {
      return 'Nodes: [], Edges: 0';
    }
    final names = model.nodes.map((n) => n.templateKey).join(', ');
    return 'Nodes: [$names], Edges: ${model.edges.length}';
  }

  List<String> _collectAllValidLabelKeys() {
    final seen = <String>{};
    final ordered = <String>[];
    for (final q in QuestionFlow.all) {
      for (final opt in q.options) {
        if (seen.add(opt.labelKey)) {
          ordered.add(opt.labelKey);
        }
      }
    }
    return List<String>.unmodifiable(ordered);
  }
}
