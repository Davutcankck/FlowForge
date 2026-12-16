import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../services/model_manager.dart';
import '../wizard/flow_controller.dart';
import '../wizard/wizard_screen.dart';
import 'prompt_controller.dart';

/// Model boyutu, gerekçe, Wi-Fi önerisi ve açık kullanıcı onayı ekranı (NFR-09).
///
/// Kullanıcı açıkça onay düğmesine basmadan hiçbir ağ isteği başlatılmaz.
class ModelDownloadScreen extends ConsumerWidget {
  const ModelDownloadScreen({super.key});

  String _errorMessage(LocalModelState state, AppLang lang) {
    switch (state.errorKind) {
      case ModelErrorKind.insufficientDiskSpace:
        return AppStrings.format(
          'model.errorInsufficientDisk',
          lang,
          {'required': state.descriptor.requiredFreeMbLabel},
        );
      case ModelErrorKind.hashMismatch:
        return AppStrings.lookup('model.errorHashMismatch', lang);
      case ModelErrorKind.networkOrIo:
      case null:
        return AppStrings.lookup('model.errorNetwork', lang);
    }
  }

  void _skipToWizard(BuildContext context, WidgetRef ref) {
    ref.read(flowControllerProvider.notifier).startNewWorkflow();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const WizardScreen()),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(appLangProvider);
    final modelState = ref.watch(localModelStateProvider);
    final descriptor = modelState.descriptor;
    final colorScheme = Theme.of(context).colorScheme;
    final controller = ref.read(localModelStateProvider.notifier);

    final doneMb =
        (modelState.downloadedBytes / (1024 * 1024)).toStringAsFixed(1);
    final totalMb = descriptor.sizeMbLabel;
    final percent = (modelState.progress * 100).round();

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.lookup('model.downloadTitle', lang)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.memory_rounded,
                          color: colorScheme.primary,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            descriptor.displayName,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppStrings.lookup('model.sizeLabel', lang)),
                        Text(
                          '$totalMb MB',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppStrings.lookup('model.licenseLabel', lang)),
                        Text(
                          descriptor.licenseId,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              AppStrings.lookup('model.rationaleTitle', lang),
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              AppStrings.lookup('model.rationaleBody', lang),
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.wifi_rounded, color: colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppStrings.format(
                        'model.wifiNotice',
                        lang,
                        {'size': totalMb},
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ),
            if (modelState.status == LocalModelStatus.error) ...[
              const SizedBox(height: 16),
              Container(
                key: const Key('model_download_error_banner'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      color: colorScheme.onErrorContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _errorMessage(modelState, lang),
                        style: TextStyle(color: colorScheme.onErrorContainer),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (modelState.isDownloading) ...[
              const SizedBox(height: 20),
              LinearProgressIndicator(value: modelState.progress),
              const SizedBox(height: 10),
              Text(
                AppStrings.format(
                  'model.downloadingStatus',
                  lang,
                  {
                    'percent': percent,
                    'done': doneMb,
                    'total': totalMb,
                  },
                ),
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                key: const Key('cancel_model_download_button'),
                icon: const Icon(Icons.close_rounded),
                label: Text(
                  AppStrings.lookup('model.cancelDownloadButton', lang),
                ),
                onPressed: controller.cancelDownload,
              ),
            ],
            if (modelState.isReady) ...[
              const SizedBox(height: 20),
              Container(
                key: const Key('model_download_ready_banner'),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      color: colorScheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        AppStrings.lookup('model.readyStatus', lang),
                        style: TextStyle(
                          color: colorScheme.onSecondaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 24),
            if (!modelState.isDownloading && !modelState.isReady)
              FilledButton.icon(
                key: const Key('confirm_model_download_button'),
                icon: const Icon(Icons.download_rounded),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                label: Text(
                  AppStrings.format(
                    'model.confirmDownloadButton',
                    lang,
                    {'size': totalMb},
                  ),
                ),
                onPressed: controller.startApprovedDownload,
              ),
            const SizedBox(height: 12),
            TextButton.icon(
              key: const Key('skip_download_to_wizard_button'),
              icon: const Icon(Icons.quiz_outlined),
              label: Text(AppStrings.lookup('model.skipToWizardButton', lang)),
              onPressed: () => _skipToWizard(context, ref),
            ),
          ],
        ),
      ),
    );
  }
}
