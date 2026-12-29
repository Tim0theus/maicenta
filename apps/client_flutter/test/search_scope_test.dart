import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/features/mail/search_scope.dart';

MailFolder folder(String id, String account, String name, String role) =>
    MailFolder(
      id: id,
      accountId: account,
      displayName: name,
      role: role,
      unreadCount: 0,
      totalCount: 0,
    );

void main() {
  final folders = [
    folder('work.inbox', 'work', 'INBOX', 'inbox'),
    folder('work.projects', 'work', 'INBOX/Projekte', 'custom'),
    folder('work.alpha', 'work', 'INBOX/Projekte/Alpha', 'custom'),
    folder('work.sent', 'work', 'Gesendet', 'sent'),
    folder('home.inbox', 'home', 'INBOX', 'inbox'),
    folder('home.trips', 'home', 'Reisen', 'custom'),
  ];

  Set<String>? scoped(
    SearchScope scope,
    String selected, {
    String? largest,
    bool Function(String)? inSpace,
  }) => searchScopeMailboxIds(
    scope,
    folders: folders,
    selectedFolder: selected,
    allInboxesId: 'virtual.inboxes',
    largestAccountId: largest,
    inSpace: inSpace,
  );

  test('searches the folder, its subfolders, its account, or everything', () {
    expect(scoped(SearchScope.currentFolder, 'work.projects'), {
      'work.projects',
    });
    expect(scoped(SearchScope.subfolders, 'work.projects'), {
      'work.projects',
      'work.alpha',
    });
    expect(scoped(SearchScope.subfolders, 'work.inbox'), {
      'work.inbox',
      'work.projects',
      'work.alpha',
    });
    expect(scoped(SearchScope.currentMailbox, 'work.alpha'), {
      'work.inbox',
      'work.projects',
      'work.alpha',
      'work.sent',
    });
    expect(scoped(SearchScope.allMailboxes, 'work.alpha'), isNull);
  });

  test('views of several accounts search what they show', () {
    expect(scoped(SearchScope.currentFolder, 'virtual.inboxes'), {
      'work.inbox',
      'home.inbox',
    });
    expect(scoped(SearchScope.subfolders, 'virtual.inboxes'), {
      'work.inbox',
      'work.projects',
      'work.alpha',
      'home.inbox',
    });
    expect(
      scoped(SearchScope.currentMailbox, 'virtual.unread'),
      isNull,
      reason: 'a view of several accounts has no single mailbox',
    );
    expect(
      scoped(SearchScope.currentFolder, 'virtual.inboxes', largest: 'home'),
      {'home.inbox', 'home.trips'},
    );
  });

  test('a removed or excluded folder never broadens a restricted search', () {
    for (final scope in [
      SearchScope.currentFolder,
      SearchScope.subfolders,
      SearchScope.currentMailbox,
    ]) {
      expect(scoped(scope, 'removed.folder'), isEmpty);
      expect(
        scoped(scope, 'work.inbox', inSpace: (account) => account == 'home'),
        isEmpty,
      );
    }
    expect(scoped(SearchScope.allMailboxes, 'removed.folder'), isNull);
  });

  test('every scope stays within the active space', () {
    bool onlyHome(String account) => account == 'home';
    expect(scoped(SearchScope.allMailboxes, 'home.inbox', inSpace: onlyHome), {
      'home.inbox',
      'home.trips',
    });
    expect(
      scoped(SearchScope.currentFolder, 'virtual.inboxes', inSpace: onlyHome),
      {'home.inbox'},
    );
  });
}
