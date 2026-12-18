import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/l10n.dart';
import 'app_updates.dart';
import '../workspace/motion.dart';

enum _UpdateStage { offered, downloading, ready, restarting, failed }

/// Offers [update], downloads it on request and restarts into the new
/// version. Returns once the dialog is closed without restarting.
Future<void> showAppUpdateDialog(
  BuildContext context, {
  required AppUpdateService service,
  required AvailableAppUpdate update,
}) {
  return showMaicentaDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AppUpdateDialog(service: service, update: update),
  );
}

class AppUpdateDialog extends StatefulWidget {
  const AppUpdateDialog({
    super.key,
    required this.service,
    required this.update,
  });

  final AppUpdateService service;
  final AvailableAppUpdate update;

  @override
  State<AppUpdateDialog> createState() => _AppUpdateDialogState();
}

class _AppUpdateDialogState extends State<AppUpdateDialog> {
  _UpdateStage stage = _UpdateStage.offered;
  int progress = 0;
  String? failure;
  StreamSubscription<int>? download;

  bool get busy =>
      stage == _UpdateStage.downloading || stage == _UpdateStage.restarting;

  @override
  void dispose() {
    download?.cancel();
    super.dispose();
  }

  void startDownload() {
    setState(() {
      stage = _UpdateStage.downloading;
      progress = 0;
      failure = null;
    });
    download = widget.service.updater.download().listen(
      (percent) {
        if (mounted) setState(() => progress = percent.clamp(0, 100));
      },
      onError: (Object error) {
        if (mounted) {
          setState(() {
            stage = _UpdateStage.failed;
            failure = error.toString();
          });
        }
      },
      onDone: () {
        if (mounted && stage == _UpdateStage.downloading) {
          setState(() => stage = _UpdateStage.ready);
        }
      },
      cancelOnError: true,
    );
  }

  Future<void> restart() async {
    setState(() => stage = _UpdateStage.restarting);
    try {
      await widget.service.updater.applyAndRestart();
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        stage = _UpdateStage.failed;
        failure = error.toString();
      });
    }
  }

  /// Manual installation: open the download (or the release page) in the
  /// browser and close the dialog.
  Future<void> openDownload() async {
    final link = widget.update.downloadUrl ?? widget.update.releasePageUrl;
    final uri = link == null ? null : Uri.tryParse(link);
    final opened =
        uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!mounted) return;
    if (opened) {
      Navigator.pop(context);
    } else {
      setState(() {
        stage = _UpdateStage.failed;
        failure = context.l10n.updateDownloadLinkFailed('$link');
      });
    }
  }

  Future<void> skip() async {
    await widget.service.skipVersion(widget.update.version);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final update = widget.update;
    final size = formatDownloadSize(update.downloadSizeBytes);
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        key: const Key('app-update-dialog'),
        icon: const Icon(Icons.system_update_alt_outlined),
        title: Text(switch (stage) {
          _UpdateStage.ready => l10n.updateTitleReady,
          _UpdateStage.failed => l10n.updateTitleFailed,
          _ => l10n.updateTitleAvailable,
        }),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.updateVersionAvailable(
                  update.version,
                  update.currentVersion,
                ),
              ),
              if (size.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.updateDownloadSize(size),
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (update.releaseNotes.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  l10n.updateReleaseNotes,
                  style: theme.textTheme.titleSmall,
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.dividerColor),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(10),
                      child: SelectableText(
                        update.releaseNotes,
                        key: const Key('app-update-notes'),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ..._stageDetails(theme, l10n),
            ],
          ),
        ),
        actions: _actions(l10n),
      ),
    );
  }

  List<Widget> _stageDetails(ThemeData theme, AppLocalizations l10n) {
    switch (stage) {
      case _UpdateStage.offered when !widget.service.updater.installsInApp:
        return [
          Text(l10n.updateManualInstallHint, style: theme.textTheme.bodySmall),
        ];
      case _UpdateStage.offered:
        return [Text(l10n.updateRestartHint, style: theme.textTheme.bodySmall)];
      case _UpdateStage.downloading:
        return [
          LinearProgressIndicator(
            key: const Key('app-update-progress'),
            value: progress == 0 ? null : progress / 100,
          ),
          const SizedBox(height: 6),
          Text(l10n.updateDownloading(progress)),
        ];
      case _UpdateStage.ready:
        return [Text(l10n.updateReadyHint)];
      case _UpdateStage.restarting:
        return [
          const LinearProgressIndicator(),
          const SizedBox(height: 6),
          Text(l10n.updateRestarting),
        ];
      case _UpdateStage.failed:
        return [
          Text(
            failure ?? l10n.updateUnknownError,
            key: const Key('app-update-failure'),
            style: TextStyle(color: theme.colorScheme.error),
          ),
        ];
    }
  }

  List<Widget> _actions(AppLocalizations l10n) {
    switch (stage) {
      case _UpdateStage.offered:
        return [
          TextButton(
            key: const Key('app-update-skip'),
            onPressed: skip,
            child: Text(l10n.updateSkipVersion),
          ),
          TextButton(
            key: const Key('app-update-later'),
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.updateLater),
          ),
          if (widget.service.updater.installsInApp)
            FilledButton(
              key: const Key('app-update-install'),
              onPressed: startDownload,
              child: Text(l10n.updateNow),
            )
          else
            FilledButton(
              key: const Key('app-update-open-download'),
              onPressed: openDownload,
              child: Text(l10n.updateDownload),
            ),
        ];
      case _UpdateStage.downloading:
      case _UpdateStage.restarting:
        return const [];
      case _UpdateStage.ready:
        return [
          TextButton(
            key: const Key('app-update-next-start'),
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.updateOnNextStart),
          ),
          FilledButton(
            key: const Key('app-update-restart'),
            onPressed: restart,
            child: Text(l10n.updateRestartNow),
          ),
        ];
      case _UpdateStage.failed:
        return [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.updateClose),
          ),
          FilledButton(
            key: const Key('app-update-retry'),
            onPressed: widget.service.updater.installsInApp
                ? startDownload
                : openDownload,
            child: Text(l10n.updateRetry),
          ),
        ];
    }
  }
}
