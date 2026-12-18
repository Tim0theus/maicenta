import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';

/// Account and folder a message is filed in, named in lists that mix
/// folders such as searches and All Inboxes.
@immutable
class MessageOrigin {
  const MessageOrigin({
    required this.account,
    required this.folder,
    required this.icon,
  });

  final String account;

  /// The folder's display name; `null` when the folder is not listed.
  final String? folder;
  final IconData icon;

  String get label => switch (folder) {
    final folder? => '$account · $folder',
    null => account,
  };

  @override
  bool operator ==(Object other) =>
      other is MessageOrigin &&
      other.account == account &&
      other.folder == folder &&
      other.icon == icon;

  @override
  int get hashCode => Object.hash(account, folder, icon);
}

/// The small "account · folder" note beside a list row's date.
class MessageOriginLabel extends StatelessWidget {
  const MessageOriginLabel({super.key, required this.origin});

  final MessageOrigin origin;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final muted = MaicentaPalette.of(context).mutedText;
    return Tooltip(
      message: switch (origin.folder) {
        final folder? => l10n.messageOriginTooltip(origin.account, folder),
        null => l10n.messageOriginAccountTooltip(origin.account),
      },
      waitDuration: const Duration(milliseconds: 400),
      child: Padding(
        padding: const EdgeInsets.only(left: 6, right: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(origin.icon, size: 11, color: muted),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                origin.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 9.5, color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
