import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../eval/eval_runner_screen.dart';
import '../prompt/model_download_screen.dart';
import '../prompt/prompt_controller.dart';
import 'settings_controller.dart';

/// Dil (TR/EN), tema (Sistem/Açık/Koyu) ve cihaz içi model yönetimi ekranı (SDD 6.1, FR-12).
/// Alt kısımdaki sürüm etiketine 5 kez dokunulduğunda gizli geliştirici ölçüm ekranı açılır.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int _devTapCount = 0;

  Future<void> _confirmDeleteModel(
    BuildContext context,
    WidgetRef ref,
    AppLang lang,
  ) async {
    final modelState = ref.read(localModelStateProvider);
    final descriptor = modelState.descriptor;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(AppStrings.lookup('settings.modelDeleteTitle', lang)),
          content: Text(
            AppStrings.format(
              'settings.modelDeleteBody',
              lang,
              {
                'name': descriptor.displayName,
                'size': descriptor.sizeMbLabel,
              },
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(AppStrings.lookup('common.cancel', lang)),
            ),
            FilledButton(
              key: const Key('confirm_delete_model_dialog_button'),
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(AppStrings.lookup('common.delete', lang)),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(localModelStateProvider.notifier).deleteModel();
    }
  }

  void _onVersionTap() {
    _devTapCount++;
    if (_devTapCount >= 5) {
      _devTapCount = 0;
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => const EvalRunnerScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsControllerProvider);
    final lang = settings.lang;
    final modelState = ref.watch(localModelStateProvider);
    final descriptor = modelState.descriptor;
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(AppStrings.lookup('settings.title', lang)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              AppStrings.lookup('settings.languageTitle', lang),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SegmentedButton<AppLang>(
              key: const Key('settings_language_selector'),
              segments: [
                ButtonSegment<AppLang>(
                  value: AppLang.tr,
                  label: Text(AppStrings.lookup('settings.languageTr', lang)),
                ),
                ButtonSegment<AppLang>(
                  value: AppLang.en,
                  label: Text(AppStrings.lookup('settings.languageEn', lang)),
                ),
              ],
              selected: {settings.lang},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  ref
                      .read(settingsControllerProvider.notifier)
                      .setLang(selection.first);
                }
              },
            ),
            const SizedBox(height: 28),
            Text(
              AppStrings.lookup('settings.themeTitle', lang),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              key: const Key('settings_theme_selector'),
              segments: [
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.system,
                  icon: const Icon(Icons.brightness_auto_outlined, size: 18),
                  label: Text(AppStrings.lookup('settings.themeSystem', lang)),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.light,
                  icon: const Icon(Icons.light_mode_outlined, size: 18),
                  label: Text(AppStrings.lookup('settings.themeLight', lang)),
                ),
                ButtonSegment<ThemeMode>(
                  value: ThemeMode.dark,
                  icon: const Icon(Icons.dark_mode_outlined, size: 18),
                  label: Text(AppStrings.lookup('settings.themeDark', lang)),
                ),
              ],
              selected: {settings.themeMode},
              onSelectionChanged: (selection) {
                if (selection.isNotEmpty) {
                  ref
                      .read(settingsControllerProvider.notifier)
                      .setThemeMode(selection.first);
                }
              },
            ),
            const SizedBox(height: 28),
            Text(
              AppStrings.lookup('settings.modelSectionTitle', lang),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: colorScheme.outlineVariant),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                leading: Icon(
                  modelState.isReady
                      ? Icons.check_circle_outline_rounded
                      : Icons.memory_rounded,
                  color: colorScheme.primary,
                ),
                title: Text(
                  descriptor.displayName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  AppStrings.format(
                    modelState.isReady
                        ? 'settings.modelStatusReady'
                        : 'settings.modelStatusNotInstalled',
                    lang,
                    {
                      'size': descriptor.sizeMbLabel,
                      'license': descriptor.licenseId,
                    },
                  ),
                ),
                trailing: modelState.isReady
                    ? TextButton(
                        key: const Key('settings_delete_model_button'),
                        onPressed: () =>
                            _confirmDeleteModel(context, ref, lang),
                        child: Text(
                          AppStrings.lookup('settings.modelDeleteButton', lang),
                          style: TextStyle(color: colorScheme.error),
                        ),
                      )
                    : TextButton(
                        key: const Key('settings_download_model_button'),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const ModelDownloadScreen(),
                            ),
                          );
                        },
                        child: Text(
                          AppStrings.lookup('prompt.openDownloadButton', lang),
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 32),
            Center(
              child: GestureDetector(
                key: const Key('settings_version_footer'),
                onTap: _onVersionTap,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    AppStrings.lookup('settings.versionFooter', lang),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
