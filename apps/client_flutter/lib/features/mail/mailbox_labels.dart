import 'package:flutter/widgets.dart';

import '../../l10n/l10n.dart';
import 'folder_tree.dart';
import 'mail_data.dart';

String mailboxDisplayName(BuildContext context, MailFolder folder) {
  final localizations = context.l10n;
  return switch (folder.role) {
    'inbox' => localizations.mailboxInbox,
    'drafts' => localizations.mailboxDrafts,
    'sent' => localizations.mailboxSent,
    'archive' => localizations.mailboxArchive,
    'trash' => localizations.mailboxTrash,
    'junk' => localizations.mailboxJunk,
    _ => customFolderPath(folder.displayName).leaf,
  };
}
