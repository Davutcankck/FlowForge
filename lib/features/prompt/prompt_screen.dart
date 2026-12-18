import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/flow_planner.dart';
import '../../core/l10n/app_strings.dart';
import '../../services/local_llm_client.dart';
import '../preview/preview_screen.dart';
import '../wizard/flow_controller.dart';
import '../wizard/wizard_screen.dart';
import 'model_download_screen.dart';
import 'prompt_controller.dart';

/// Doğal dilde yazarak akış kurma ekranı (FR-13, FR-17, SDD 6.1 & 14.4).
///
/// - Sonuç her zaman [PreviewScreen]'e düşer; kullanıcı onaylamadan dışa aktarma yapılmaz.
/// - Planlama sırasında ilerleme göstergesi ve **İptal** düğmesi gösterilir; iptalde
///   model bellekten bırakılır (`unload`), önceki [FlowState] korunur ve kilitlenme
///   olmadan yeniden planlama başlatılabilir.
/// - Model yoksa, hata verirse veya 3 denemede geçerli seçim üretemezse
///   uygulama çökmez ve [WizardScreen] yedeğine geçer.
/// - Ekran kapandığında yüklü cihaz içi model bellekten bırakılır (`unload`).
class PromptScreen extends ConsumerStatefulWidget {
  const PromptScreen({super.key});

  @override
  ConsumerState<PromptScreen> createState() => _PromptScreenState();
}

class _PromptScreenState extends ConsumerState<PromptScreen> {
  final TextEditingController _textController = TextEditingController();
  LocalLlmClient? _cachedLocalClient;
  PlanningCancellationToken? _activeCancelToken;
  PlanningProgress? _progress;
  bool _isPlanning = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cachedLocalClient = ref.read(localLlmClientProvider);
  }

  @override
  void dispose() {
    _activeCancelToken?.cancel();
    _textController.dispose();
    final client = _cachedLocalClient;
    if (client != null) {
      unawaited(client.unload());
    }
    super.dispose();
  }

  Future<void> _generateWorkflow(AppLang lang) async {
    final text = _textController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppStrings.lookup('prompt.emptyError', lang))),
      );
      return;
    }

    final runToken = PlanningCancellationToken();
    setState(() {
      _activeCancelToken = runToken;
      _isPlanning = true;
      _progress = const PlanningProgress(completedSteps: 0);
    });

    final engine = ref.read(flowEngineProvider);
    final llmClient = ref.read(activeLlmClientProvider);
    final options = ref.read(plannerOptionsProvider);

    final planner = FlowPlanner(
      engine: engine,
      client: llmClient,
      lang: lang,
      extractParameters: options.extractParameters,
      maxRepairRounds: options.maxRepairRounds,
    );

    final result = await planner.plan(
      text,
      mode: options.mode,
      cancellationToken: runToken,
      onProgress: (nextProgress) {
        if (!mounted || runToken.isCancelled) return;
        setState(() {
          _progress = nextProgress;
        });
      },
    );

    if (!mounted ||
        runToken.isCancelled ||
        result.status == PlannerStatus.cancelled) {
      return;
    }

    setState(() {
      if (identical(_activeCancelToken, runToken)) {
        _activeCancelToken = null;
      }
      _isPlanning = false;
      _progress = null;
    });

    ref.read(flowControllerProvider.notifier).loadPlannedState(result.state);

    if (result.status == PlannerStatus.completed) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const PreviewScreen()),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppStrings.lookup('prompt.fallbackSnack', lang)),
        ),
      );
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const WizardScreen()),
      );
    }
  }

  Future<void> _cancelPlanning(AppLang lang) async {
    final token = _activeCancelToken;
    _activeCancelToken = null;
    token?.cancel();

    if (mounted) {
      setState(() {
        _isPlanning = false;
        _progress = null;
      });
    }

    await ref.read(localLlmClientProvider).unload();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.lookup('prompt.planningCancelledSnack', lang)),
      ),
    );
  }

  void _openWizardDirectly() {
    ref.read(flowControllerProvider.notifier).startNewWorkflow();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const WizardScreen()),
    );
  }

  void _openModelDownload() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const ModelDownloadScreen()),
    );
  }

  String _formatProgressLabel(AppLang lang) {
    final p = _progress;
    final steps = p?.completedSteps ?? 0;
    if (p != null && p.isExtractingParams) {
      return AppStrings.format(
        'prompt.planningParamsProgress',
        lang,
        {'steps': steps},
      );
    }
    return AppStrings.format(
      'prompt.planningStepProgress',
      lang,
      {'steps': steps + 1},
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLangProvider);
    final modelState = ref.watch(localModelStateProvider);
    final descriptor = modelState.descriptor;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.lookup('prompt.title', lang)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              key: const Key('prompt_model_status_card'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: modelState.isReady
                    ? colorScheme.secondaryContainer
                    : colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    modelState.isReady
                        ? Icons.check_circle_outline_rounded
                        : Icons.download_for_offline_outlined,
                    color: modelState.isReady
                        ? colorScheme.onSecondaryContainer
                        : colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      modelState.isReady
                          ? AppStrings.format(
                              'prompt.modelReadyBadge',
                              lang,
                              {'name': descriptor.displayName},
                            )
                          : AppStrings.format(
                              'prompt.modelMissingBadge',
                              lang,
                              {'size': descriptor.sizeMbLabel},
                            ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  if (!modelState.isReady)
                    TextButton(
                      key: const Key('open_model_download_button'),
                      onPressed: _isPlanning ? null : _openModelDownload,
                      child: Text(
                        AppStrings.lookup('prompt.openDownloadButton', lang),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              AppStrings.lookup('prompt.subtitle', lang),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('prompt_input_field'),
              controller: _textController,
              enabled: !_isPlanning,
              minLines: 4,
              maxLines: 7,
              decoration: InputDecoration(
                labelText: AppStrings.lookup('prompt.inputLabel', lang),
                hintText: AppStrings.lookup('prompt.inputHint', lang),
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_isPlanning) ...[
              const SizedBox(height: 16),
              Container(
                key: const Key('planning_progress_card'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const LinearProgressIndicator(),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _formatProgressLabel(lang),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        OutlinedButton.icon(
                          key: const Key('cancel_planning_button'),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          label: Text(
                            AppStrings.lookup(
                              'prompt.cancelPlanningButton',
                              lang,
                            ),
                          ),
                          onPressed: () => _cancelPlanning(lang),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('generate_workflow_button'),
              icon: _isPlanning
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.auto_awesome_rounded),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(54),
              ),
              label: Text(
                AppStrings.lookup(
                  _isPlanning ? 'prompt.generating' : 'prompt.generateButton',
                  lang,
                ),
              ),
              onPressed: _isPlanning ? null : () => _generateWorkflow(lang),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('prompt_use_wizard_button'),
              icon: const Icon(Icons.quiz_outlined),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              label: Text(AppStrings.lookup('prompt.useWizardButton', lang)),
              onPressed: _isPlanning ? null : _openWizardDirectly,
            ),
          ],
        ),
      ),
    );
  }
}
