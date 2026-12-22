import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../state/app_update_provider.dart';
import '../state/app_update_service.dart';
import '../state/providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final updateState = ref.watch(appUpdateProvider);
    final controller = ref.read(appUpdateProvider.notifier);
    final locale = ref.watch(appLocaleProvider);

    return Scaffold(
      appBar: AppBar(title: Text(appText(context, 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    appText(context, 'Language'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(appText(context, 'Choose your preferred app language.')),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: locale.languageCode,
                    decoration: InputDecoration(
                      labelText: appText(context, 'Language'),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'en', child: Text('English')),
                      DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
                    ],
                    onChanged: (languageCode) async {
                      if (languageCode == null) return;
                      ref.read(appLocaleProvider.notifier).state =
                          Locale(languageCode);
                      final saved = await ref
                          .read(preferencesProvider)
                          .setString(appLanguagePreferenceKey, languageCode);
                      if (!context.mounted || saved) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            appText(context, 'Could not save language choice.'),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    appText(context, 'App version'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    appText(
                      context,
                      'Installed version: {version}{build}',
                      values: {
                        'version': updateState.installedVersion ??
                            appText(context, 'Checking…'),
                        'build': updateState.installedVersionCode == null
                            ? ''
                            : appText(
                                context,
                                ' (build {code})',
                                values: {
                                  'code': updateState.installedVersionCode,
                                },
                              ),
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  _UpdateStatusMessage(state: updateState),
                  if (updateState.isDownloading) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: updateState.totalBytes > 0
                          ? updateState.progress.clamp(0, 1)
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      updateState.totalBytes > 0
                          ? appText(
                              context,
                              'Downloading {percent}%',
                              values: {
                                'percent': (updateState.progress * 100).round(),
                              },
                            )
                          : appText(context, 'Downloading…'),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                  if (updateState.update != null &&
                      updateState.status ==
                          AppUpdateStatus.updateAvailable) ...[
                    const SizedBox(height: 8),
                    Text(
                      appText(
                        context,
                        'Latest version: {version}',
                        values: {'version': updateState.update!.latestVersion},
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: updateState.status == AppUpdateStatus.checking ||
                            updateState.isDownloading
                        ? null
                        : () => _checkForUpdates(context, ref),
                    icon: updateState.status == AppUpdateStatus.checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.system_update_alt_rounded),
                    label: Text(appText(context, 'Check for Updates')),
                  ),
                  if (updateState.update != null &&
                      updateState.status ==
                          AppUpdateStatus.updateAvailable) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => showAppUpdateDialog(
                        context,
                        ref,
                        updateState.update!,
                      ),
                      child: Text(appText(context, 'View update')),
                    ),
                  ],
                  if (updateState.isDownloaded) ...[
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: controller.installDownloadedUpdate,
                      child: Text(appText(context, 'Install update')),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _checkForUpdates(BuildContext context, WidgetRef ref) async {
    final controller = ref.read(appUpdateProvider.notifier);
    await controller.checkForUpdate();
    if (!context.mounted) return;

    final state = ref.read(appUpdateProvider);
    final release = state.update;
    if (release != null && state.status == AppUpdateStatus.updateAvailable) {
      await showAppUpdateDialog(context, ref, release);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          appText(context, state.message ?? 'Update check complete.'),
        ),
      ),
    );
  }
}

class _UpdateStatusMessage extends StatelessWidget {
  const _UpdateStatusMessage({required this.state});

  final AppUpdateState state;

  @override
  Widget build(BuildContext context) {
    final message = appText(
      context,
      state.message ??
          switch (state.status) {
            AppUpdateStatus.idle => 'Check for the latest CostPilot release.',
            AppUpdateStatus.checking => 'Checking for updates…',
            AppUpdateStatus.upToDate => 'You are using the latest version.',
            AppUpdateStatus.updateAvailable => 'A new version is available.',
            AppUpdateStatus.downloading => 'Downloading update…',
            AppUpdateStatus.downloaded => 'Update downloaded.',
            AppUpdateStatus.installing => 'Opening Android installer…',
            AppUpdateStatus.error => 'Update check failed.',
            AppUpdateStatus.unsupported =>
              'In-app APK updates are available on Android only.',
          },
    );
    final isError = state.status == AppUpdateStatus.error;

    return Text(
      message,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: isError ? Theme.of(context).colorScheme.error : null,
          ),
    );
  }
}

Future<void> showAppUpdateDialog(
  BuildContext context,
  WidgetRef ref,
  AppUpdateInfo update,
) {
  return showDialog<void>(
    context: context,
    barrierDismissible: !update.forceUpdate,
    builder: (dialogContext) => PopScope(
      canPop: !update.forceUpdate,
      child: Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(appUpdateProvider);
          final controller = ref.read(appUpdateProvider.notifier);
          return AlertDialog(
            title: Text(appText(context, 'New Update Available!')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    appText(
                      context,
                      'CostPilot {version}',
                      values: {'version': update.latestVersion},
                    ),
                  ),
                  if (update.releaseNotes.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(update.releaseNotes),
                  ],
                  if (state.isDownloading) ...[
                    const SizedBox(height: 18),
                    LinearProgressIndicator(
                      value: state.totalBytes > 0
                          ? state.progress.clamp(0, 1)
                          : null,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      state.totalBytes > 0
                          ? appText(
                              context,
                              'Downloading {percent}%',
                              values: {
                                'percent': (state.progress * 100).round(),
                              },
                            )
                          : appText(context, 'Downloading…'),
                    ),
                  ],
                  if (state.message != null &&
                      state.status != AppUpdateStatus.updateAvailable) ...[
                    const SizedBox(height: 12),
                    Text(
                      appText(context, state.message!),
                      style: TextStyle(
                        color: state.status == AppUpdateStatus.error
                            ? Theme.of(context).colorScheme.error
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              if (!update.forceUpdate)
                TextButton(
                  onPressed: state.isDownloading
                      ? null
                      : () async {
                          await controller.dismissOptionalUpdate();
                          if (dialogContext.mounted) {
                            Navigator.of(dialogContext).pop();
                          }
                        },
                  child: Text(appText(context, 'Later')),
                ),
              FilledButton(
                onPressed: state.isDownloading ||
                        state.status == AppUpdateStatus.installing
                    ? null
                    : () async {
                        if (state.isDownloaded) {
                          await controller.installDownloadedUpdate();
                          return;
                        }
                        final downloaded = await controller.downloadUpdate();
                        if (downloaded) {
                          await controller.installDownloadedUpdate();
                        }
                      },
                child: Text(
                  appText(
                    context,
                    state.isDownloading
                        ? 'Downloading…'
                        : state.status == AppUpdateStatus.installing
                            ? 'Opening Android installer…'
                            : state.isDownloaded
                                ? 'Install update'
                                : 'Update Now',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
