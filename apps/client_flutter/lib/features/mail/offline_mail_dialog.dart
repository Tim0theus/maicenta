import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import 'mail_data.dart';

/// What an account keeps on this device for offline use.
class OfflineMailChoice {
  const OfflineMailChoice({required this.period, required this.attachments});

  final OfflineMailPeriod period;
  final bool attachments;
}

/// The short name of [period], for example "3 Monate".
String offlinePeriodLabel(AppLocalizations l10n, OfflineMailPeriod period) {
  return switch (period) {
    OfflineMailPeriod.oneMonth => l10n.offlinePeriodOneMonth,
    OfflineMailPeriod.threeMonths => l10n.offlinePeriodThreeMonths,
    OfflineMailPeriod.twelveMonths => l10n.offlinePeriodTwelveMonths,
    OfflineMailPeriod.all => l10n.offlinePeriodAll,
  };
}

String _offlinePeriodTooltip(AppLocalizations l10n, OfflineMailPeriod period) {
  return switch (period) {
    OfflineMailPeriod.oneMonth => l10n.offlinePeriodOneMonthTooltip,
    OfflineMailPeriod.threeMonths => l10n.offlinePeriodThreeMonthsTooltip,
    OfflineMailPeriod.twelveMonths => l10n.offlinePeriodTwelveMonthsTooltip,
    OfflineMailPeriod.all => l10n.offlinePeriodAllTooltip,
  };
}

/// Chooses how far back an account's mail is downloaded for offline use and
/// whether attachments come along. Returns the choice when saved, or `null`
/// when cancelled.
class OfflineMailDialog extends StatefulWidget {
  const OfflineMailDialog({super.key, required this.account});

  final MailAccountConfig account;

  @override
  State<OfflineMailDialog> createState() => _OfflineMailDialogState();
}

class _OfflineMailDialogState extends State<OfflineMailDialog> {
  late OfflineMailPeriod period = widget.account.offlinePeriod;
  late bool attachments = widget.account.offlineAttachments;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final hintStyle = TextStyle(fontSize: 12, color: palette.mutedText);
    return AlertDialog(
      title: Text(l10n.offlineDialogTitle(widget.account.displayName)),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.offlineDialogIntro),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<OfflineMailPeriod>(
                key: const Key('offline-period'),
                showSelectedIcon: false,
                segments: [
                  for (final option in OfflineMailPeriod.values)
                    ButtonSegment(
                      value: option,
                      label: Text(
                        offlinePeriodLabel(l10n, option),
                        key: Key('offline-period-${option.key}'),
                      ),
                      tooltip: _offlinePeriodTooltip(l10n, option),
                    ),
                ],
                selected: {period},
                onSelectionChanged: (selection) =>
                    setState(() => period = selection.single),
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              key: const Key('offline-attachments'),
              contentPadding: EdgeInsets.zero,
              value: attachments,
              onChanged: (value) => setState(() => attachments = value),
              title: Text(l10n.offlineAttachments),
              subtitle: Text(l10n.offlineAttachmentsHint, style: hintStyle),
            ),
            if (widget.account.provider == 'microsoft_graph') ...[
              const SizedBox(height: 4),
              Text(l10n.offlineMicrosoftHint, style: hintStyle),
            ],
            const SizedBox(height: 8),
            Text(l10n.offlineKeepsDownloads, style: hintStyle),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.workspaceCancel),
        ),
        FilledButton(
          key: const Key('offline-save'),
          onPressed: () => Navigator.pop(
            context,
            OfflineMailChoice(period: period, attachments: attachments),
          ),
          child: Text(l10n.workspaceSave),
        ),
      ],
    );
  }
}
