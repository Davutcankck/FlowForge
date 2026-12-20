import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../eval/eval_runner_screen.dart';
import '../export/n8n_api_controller.dart';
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
  final TextEditingController _n8nUrlController = TextEditingController();
  final TextEditingController _n8nApiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(_loadN8nSettings);
  }

  Future<void> _loadN8nSettings() async {
    final store = ref.read(secureStoreProvider);
    final url = await store.readBaseUrl();
    final key = await store.readApiKey();
    if (!mounted) return;
    if (url != null) _n8nUrlController.text = url;
    if (key != null) _n8nApiKeyController.text = key;
  }

  Future<void> _saveN8nSettings(AppLang lang) async {
    final store = ref.read(secureStoreProvider);
    await store.writeBaseUrl(_n8nUrlController.text.trim());
    await store.writeApiKey(_n8nApiKeyController.text.trim());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings.lookup('settings.n8nSavedSnack', lang))),
    );
  }

  Future<void> _clearN8nSettings(AppLang lang) async {
    await ref.read(secureStoreProvider).clearAll();
    _n8nUrlController.clear();
    _n8nApiKeyController.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppStrings.lookup('settings.n8nClearedSnack', lang)),
      ),
    );
  }

  @override
  void dispose() {
    _n8nUrlController.dispose();
    _n8nApiKeyController.dispose();
    super.dispose();
  }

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
            const SizedBox(height: 28),
            Text(
              AppStrings.lookup('settings.n8nSectionTitle', lang),
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('settings_n8n_url_field'),
              controller: _n8nUrlController,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: AppStrings.lookup('settings.n8nUrlLabel', lang),
                hintText: AppStrings.lookup('settings.n8nUrlHint', lang),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('settings_n8n_api_key_field'),
              controller: _n8nApiKeyController,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: AppStrings.lookup('settings.n8nApiKeyLabel', lang),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              AppStrings.lookup('settings.n8nSecurityNote', lang),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('settings_save_n8n_button'),
                    icon: const Icon(Icons.save_outlined, size: 18),
                    label: Text(AppStrings.lookup('common.save', lang)),
                    onPressed: () => _saveN8nSettings(lang),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  key: const Key('settings_clear_n8n_button'),
                  onPressed: () => _clearN8nSettings(lang),
                  child: Text(AppStrings.lookup('settings.n8nClearButton', lang)),
                ),
              ],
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
