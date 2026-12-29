import 'folder_tree.dart';
import 'mail_data.dart';

/// Where a mail search looks, chosen next to the search field.
enum SearchScope {
  /// Only the selected folder.
  currentFolder,

  /// The selected folder and the folders nested below it.
  subfolders,

  /// Every folder of the selected folder's account.
  currentMailbox,

  /// Every folder of every account, within the active space.
  allMailboxes,
}

/// The folders a search in [scope] covers, or `null` for all mail.
///
/// [selectedFolder] is the folder or view the user is in. Views that combine
/// accounts, such as All Inboxes, have no single account: there the current
/// mailbox is every account. [largestAccountId] is the account whose largest
/// mail is listed. [inSpace] limits all scopes to the accounts of the active
/// space.
Set<String>? searchScopeMailboxIds(
  SearchScope scope, {
  required List<MailFolder> folders,
  required String selectedFolder,
  required String allInboxesId,
  String? largestAccountId,
  bool Function(String accountId)? inSpace,
}) {
  final spaceFolders = [
    for (final folder in folders)
      if (inSpace == null || inSpace(folder.accountId)) folder,
  ];
  Set<String>? everything() =>
      inSpace == null ? null : {for (final folder in spaceFolders) folder.id};
  Set<String> ofAccount(String accountId) => {
    for (final folder in spaceFolders)
      if (folder.accountId == accountId) folder.id,
  };

  final selected = spaceFolders
      .where((folder) => folder.id == selectedFolder)
      .firstOrNull;
  // A folder that was removed or is no longer visible cannot authorize
  // searching another account. Only explicit virtual views combine accounts.
  if (scope != SearchScope.allMailboxes &&
      largestAccountId == null &&
      selected == null &&
      !selectedFolder.startsWith('virtual.')) {
    return <String>{};
  }
  final accountId = largestAccountId ?? selected?.accountId;
  final inboxes = selectedFolder == allInboxesId
      ? [
          for (final folder in spaceFolders)
            if (folder.role == 'inbox') folder,
        ]
      : null;

  switch (scope) {
    case SearchScope.allMailboxes:
      return everything();
    case SearchScope.currentMailbox:
      return accountId == null ? everything() : ofAccount(accountId);
    case SearchScope.currentFolder:
      if (largestAccountId != null) return ofAccount(largestAccountId);
      if (inboxes != null) return {for (final inbox in inboxes) inbox.id};
      return selected == null ? everything() : {selected.id};
    case SearchScope.subfolders:
      if (largestAccountId != null) return ofAccount(largestAccountId);
      final roots = inboxes ?? [?selected];
      if (roots.isEmpty) return everything();
      return {
        for (final root in roots)
          ...folderWithDescendants(
            spaceFolders.where((folder) => folder.accountId == root.accountId),
            root.id,
          ),
      };
  }
}

/// [folderId] and every folder nested below it in the folder pane.
Set<String> folderWithDescendants(
  Iterable<MailFolder> accountFolders,
  String folderId,
) {
  final children = <String, List<String>>{};
  for (final entry in buildFolderTree(accountFolders.toList())) {
    final parent = entry.parentId;
    if (parent != null) {
      children.putIfAbsent(parent, () => []).add(entry.folder.id);
    }
  }
  final result = <String>{};
  final pending = [folderId];
  while (pending.isNotEmpty) {
    final id = pending.removeLast();
    if (result.add(id)) pending.addAll(children[id] ?? const []);
  }
  return result;
}
