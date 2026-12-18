import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/eval_dataset.dart';
import '../../core/ai/eval_harness.dart';
import '../../core/ai/eval_models.dart';
import '../../core/ai/flow_planner.dart';
import '../../core/ai/keyword_baseline_client.dart';
import '../../core/l10n/app_strings.dart';
import '../prompt/prompt_controller.dart';
import '../saved/saved_workflows_controller.dart';
import '../wizard/flow_controller.dart';

/// Gizli geliştirici ölçüm ekranı (SDD 14.7 & FR-20).
///
/// `SettingsScreen` altındaki sürüm etiketine art arda 5 kez dokunularak açılır.
/// Gerçek Android cihazda Koşul A/B/C/D koşumlarını yapar, sıcaklık 0 ve 3 tekrar
/// protokolüyle cihaz üstverili CSV çıktısını `ExportShareService` üzerinden paylaşır.
class EvalRunnerScreen extends ConsumerStatefulWidget {
  const EvalRunnerScreen({super.key});

  @override
  ConsumerState<EvalRunnerScreen> createState() => _EvalRunnerScreenState();
}

class _EvalRunnerScreenState extends ConsumerState<EvalRunnerScreen> {
  static const _channel = MethodChannel('com.example.flowforge/storage');

  EvalSplit? _selectedSplit = EvalSplit.dev; // null = tümü (100)
  final Set<EvalCondition> _selectedConditions = <EvalCondition>{
    EvalCondition.keywordBaseline,
    EvalCondition.localStepByStepWithRepair,
  };

  bool _isRunning = false;
  PlanningCancellationToken? _cancelToken;
  String _progressText = '';
  double _progressValue = 0;
  List<EvalRunRow> _rows = const <EvalRunRow>[];
  String _reportPreview = '';

  @override
  void dispose() {
    _cancelToken?.cancel();
    super.dispose();
  }

  Future<EvalDeviceInfo> _readDeviceInfo() async {
    final descriptor = ref.read(modelDescriptorProvider);
    var deviceModel = 'Unknown';
    var androidSdk = 0;
    var abi = 'unknown';

    try {
      final info = await _channel.invokeMapMethod<String, dynamic>(
        'getDeviceInfo',
      );
      if (info != null) {
        deviceModel = (info['deviceModel'] as String?) ?? 'Unknown';
        androidSdk = (info['androidSdk'] as int?) ?? 0;
        abi = (info['abi'] as String?) ?? 'unknown';
      }
    } catch (_) {}

    return EvalDeviceInfo(
      deviceModel: deviceModel,
      androidSdk: androidSdk,
      abi: abi,
      modelId: descriptor.id,
      modelBytes: descriptor.expectedBytes,
      modelSha256: descriptor.sha256,
      temperature: 0.0,
    );
  }

  Future<void> _startEval(AppLang lang) async {
    if (_selectedConditions.isEmpty) return;

    final token = PlanningCancellationToken();
    setState(() {
      _isRunning = true;
      _cancelToken = token;
      _progressValue = 0;
      _progressText = '';
      _rows = const <EvalRunRow>[];
      _reportPreview = '';
    });

    final cases = _selectedSplit == null
        ? nlEvalDataset
        : nlEvalDataset.where((c) => c.split == _selectedSplit).toList();
    final deviceInfo = await _readDeviceInfo();
    final harness = const EvalHarness();
    final allRows = <EvalRunRow>[];
    final localClient = ref.read(localLlmClientProvider);

    for (final condition in _selectedConditions) {
      if (token.isCancelled) break;
      final client = condition == EvalCondition.keywordBaseline
          ? const KeywordBaselineLlmClient()
          : localClient;

      final condRows = await harness.runCondition(
        condition: condition,
        cases: cases,
        client: client,
        deviceInfo: deviceInfo,
        repeats: 3,
        cancellationToken: token,
        onProgress: (done, total, current, repeat) {
          if (!mounted || token.isCancelled) return;
          setState(() {
            _progressValue = total == 0 ? 0 : done / total;
            _progressText = AppStrings.format(
              'eval.progressStatus',
              lang,
              {
                'cond': condition.csvName,
                'done': done,
                'total': total,
                'repeat': repeat,
              },
            );
          });
        },
      );
      allRows.addAll(condRows);
    }

    if (!mounted) return;
    setState(() {
      _isRunning = false;
      _cancelToken = null;
      _rows = allRows;
      _reportPreview = allRows.isEmpty
          ? ''
          : harness.buildMarkdownReport(
              rows: allRows,
              runTitle: 'Android On-Device Run',
            );
    });
  }

  Future<void> _cancelEval(AppLang lang) async {
    _cancelToken?.cancel();
    await ref.read(localLlmClientProvider).unload();
    if (!mounted) return;
    setState(() {
      _isRunning = false;
      _cancelToken = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.lookup('eval.cancelledSnack', lang))),
    );
  }

  Future<void> _shareCsv(AppLang lang) async {
    if (_rows.isEmpty) return;
    final csv = const EvalHarness().toCsv(_rows);
    try {
      await ref.read(exportShareServiceProvider).shareTextAsFile(
            fileName: 'flowforge_eval_results.csv',
            subject: 'FlowForge SDD 14.7 Evaluation CSV',
            content: csv,
          );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.format('eval.shareErrorSnack', lang, {'error': '$error'}),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(appLangProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.lookup('eval.title', lang)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              AppStrings.lookup('eval.subtitle', lang),
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.lookup('eval.splitLabel', lang),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(AppStrings.lookup('eval.splitDev', lang)),
                  selected: _selectedSplit == EvalSplit.dev,
                  onSelected: _isRunning
                      ? null
                      : (_) => setState(() => _selectedSplit = EvalSplit.dev),
                ),
                ChoiceChip(
                  label: Text(AppStrings.lookup('eval.splitTest', lang)),
                  selected: _selectedSplit == EvalSplit.test,
                  onSelected: _isRunning
                      ? null
                      : (_) => setState(() => _selectedSplit = EvalSplit.test),
                ),
                ChoiceChip(
                  label: Text(AppStrings.lookup('eval.splitAll', lang)),
                  selected: _selectedSplit == null,
                  onSelected: _isRunning
                      ? null
                      : (_) => setState(() => _selectedSplit = null),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.lookup('eval.conditionsLabel', lang),
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            for (final cond in EvalCondition.values)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(cond.csvName),
                value: _selectedConditions.contains(cond),
                onChanged: _isRunning
                    ? null
                    : (checked) {
                        setState(() {
                          if (checked == true) {
                            _selectedConditions.add(cond);
                          } else {
                            _selectedConditions.remove(cond);
                          }
                        });
                      },
              ),
            const SizedBox(height: 16),
            if (_isRunning) ...[
              LinearProgressIndicator(value: _progressValue),
              const SizedBox(height: 8),
              Text(_progressText, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('eval_cancel_button'),
                icon: const Icon(Icons.stop_rounded),
                label: Text(AppStrings.lookup('eval.cancelButton', lang)),
                onPressed: () => _cancelEval(lang),
              ),
            ] else ...[
              FilledButton.icon(
                key: const Key('eval_start_button'),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(AppStrings.lookup('eval.startButton', lang)),
                onPressed: _selectedConditions.isEmpty
                    ? null
                    : () => _startEval(lang),
              ),
            ],
            if (_rows.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text(
                AppStrings.format(
                  'eval.completedSummary',
                  lang,
                  {'count': _rows.length},
                ),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('eval_share_csv_button'),
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(AppStrings.lookup('eval.shareCsvButton', lang)),
                onPressed: () => _shareCsv(lang),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SelectableText(
                  _reportPreview,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
