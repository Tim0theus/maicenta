import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:maicenta/features/mail/recipients.dart';
import 'package:maicenta/main.dart';
import 'package:maicenta/features/settings/app_language.dart';
import 'package:maicenta/l10n/l10n.dart';
import 'package:maicenta/build_version.dart';
import 'package:maicenta/features/about/about_dialog.dart';
import 'package:maicenta/features/mail/account_autodiscovery.dart';
import 'package:maicenta/features/mail/account_setup_detection.dart';
import 'package:maicenta/features/mail/attachment_viewer.dart';
import 'package:maicenta/features/mail/forward_attachments.dart';
import 'package:maicenta/features/connection/server_reach.dart';
import 'package:maicenta/features/compose/compose_images.dart';
import 'package:maicenta/features/compose/compose_window.dart';
import 'package:maicenta/features/compose/recipient_suggestions.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/features/mail/mail_links.dart';
import 'package:maicenta/features/mail/message_origin.dart';
import 'package:maicenta/features/mail/trash_button.dart';
import 'package:maicenta/features/workspace/pane_resize_handle.dart';
import 'package:maicenta/features/reminders/system_notifications.dart';
import 'package:maicenta/features/workspace/german_dates.dart';
import 'package:maicenta/features/workspace/spaces.dart';
import 'package:maicenta/features/mail/oauth_service.dart';
import 'package:maicenta/features/mail/safe_message_html.dart';
import 'package:maicenta/features/startup/newer_profile_failure.dart';

void main() {
  testWidgets('shows the mail workspace by default', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());

    expect(find.text('MAICENTA'), findsOneWidget);
    expect(find.byKey(const Key('title-brand-symbol')), findsOneWidget);
    expect(find.text('Posteingang'), findsWidgets);
    expect(find.text('Willkommen bei MAICENTA'), findsWidgets);
    expect(find.text('Lokaler Offline-Modus'), findsOneWidget);
    expect(find.byKey(const Key('classic-title-bar')), findsOneWidget);
    expect(find.byKey(const Key('classic-ribbon')), findsOneWidget);
    expect(find.byKey(const Key('classic-folder-pane')), findsOneWidget);
    expect(find.byKey(const Key('classic-module-bar')), findsOneWidget);
    expect(find.byKey(const Key('classic-status-bar')), findsOneWidget);

    final readingPane = find.byKey(const Key('reading-pane'));
    final readingSubject = find.descendant(
      of: readingPane,
      matching: find.text('Willkommen bei MAICENTA'),
    );
    expect(
      tester.getTopLeft(readingSubject).dy,
      lessThan(tester.getTopLeft(readingPane).dy + 60),
    );

    final folderPane = tester.getRect(
      find.byKey(const Key('classic-folder-pane')),
    );
    final moduleBar = tester.getRect(
      find.byKey(const Key('classic-module-bar')),
    );
    expect(moduleBar.left, folderPane.left);
    expect(moduleBar.right, folderPane.right);
    expect(moduleBar.bottom, folderPane.bottom);
  });

  testWidgets('localizes namespaced standard IMAP folders in English', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Work',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    const folders = [
      MailFolder(
        id: 'work.inbox',
        accountId: 'account.work',
        displayName: 'INBOX',
        role: 'inbox',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.drafts',
        accountId: 'account.work',
        displayName: 'INBOX.Drafts',
        role: 'drafts',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.sent',
        accountId: 'account.work',
        displayName: 'INBOX.Sent',
        role: 'sent',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.trash',
        accountId: 'account.work',
        displayName: 'INBOX.Trash',
        role: 'trash',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.junk',
        accountId: 'account.work',
        displayName: 'INBOX.spambucket',
        role: 'junk',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.templates',
        accountId: 'account.work',
        displayName: 'INBOX.Templates',
        role: 'custom',
        unreadCount: 0,
        totalCount: 0,
      ),
    ];

    await tester.pumpWidget(
      MaicentaApp(
        locale: const Locale('en'),
        mailDataSource: RecordingMailDataSource(
          configuredAccounts: const [account],
          configuredFolders: folders,
          configuredMessages: const [],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Favorites'), findsOneWidget);
    expect(find.text('Inbox'), findsWidgets);
    expect(find.text('Drafts'), findsWidgets);
    expect(find.text('Sent'), findsWidgets);
    expect(find.text('Trash'), findsOneWidget);
    expect(find.text('Junk Email'), findsOneWidget);
    expect(find.text('Templates'), findsOneWidget);
    expect(find.text('INBOX.Drafts'), findsNothing);
    expect(find.text('INBOX.spambucket'), findsNothing);
  });

  testWidgets(
    'shows draft totals and updates unread badges when mail is opened',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const inboxMessage = DemoMessage(
        id: 'mail.unread',
        mailboxId: 'personal.inbox',
        sender: 'Anna',
        email: 'anna@example.org',
        subject: 'Noch ungelesen',
        preview: 'Vorschau',
        body: '<p>Nachricht</p>',
        plainText: 'Nachricht',
        time: '10:00',
        unread: true,
      );
      const draft = DemoMessage(
        id: 'mail.draft',
        mailboxId: 'personal.drafts',
        sender: 'Entwurf',
        email: 'me@example.org',
        subject: 'Mein Entwurf',
        preview: 'Entwurfstext',
        body: '<p>Entwurfstext</p>',
        plainText: 'Entwurfstext',
        time: '09:00',
        draft: true,
        editableDraft: true,
      );
      final dataSource = RecordingMailDataSource(
        configuredFolders: const [
          MailFolder(
            id: 'personal.inbox',
            displayName: 'Posteingang',
            role: 'inbox',
            unreadCount: 1,
            totalCount: 1,
          ),
          MailFolder(
            id: 'personal.drafts',
            displayName: 'Entwürfe',
            role: 'drafts',
            unreadCount: 0,
            totalCount: 1,
          ),
        ],
        configuredFavoriteFolderIds: const [
          'personal.inbox',
          'personal.drafts',
        ],
        configuredMessages: const [inboxMessage, draft],
      );

      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

      Finder badgeIn(String key) =>
          find.descendant(of: find.byKey(Key(key)), matching: find.text('1'));

      expect(badgeIn('folder-personal.inbox'), findsOneWidget);
      expect(badgeIn('folder-personal.drafts'), findsOneWidget);
      expect(badgeIn('favorite-folder-personal.drafts'), findsOneWidget);

      await tester.tap(find.byType(MessageTile).first);
      await tester.pumpAndSettle();

      expect(dataSource.updatedMessages, hasLength(1));
      expect(dataSource.updatedMessages.single.unread, isFalse);
      expect(badgeIn('folder-personal.inbox'), findsNothing);
      expect(badgeIn('favorite-folder-personal.inbox'), findsNothing);
      expect(badgeIn('folder-personal.drafts'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byType(MessageTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('message-window-toggle-read')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('floating-window-close')).last);
      await tester.pumpAndSettle();

      expect(dataSource.updatedMessages, hasLength(2));
      expect(dataSource.updatedMessages.last.unread, isTrue);
      expect(badgeIn('folder-personal.inbox'), findsOneWidget);
    },
  );

  testWidgets('qualifies duplicate favorite folder names with the account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const firstAccount = MailAccountConfig(
      id: 'account.first',
      displayName: 'Arbeit',
      email: 'first@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'first@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'first@example.org',
    );
    const secondAccount = MailAccountConfig(
      id: 'account.second',
      displayName: 'Privat',
      email: 'second@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'second@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'second@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [firstAccount, secondAccount],
      configuredFolders: const [
        MailFolder(
          id: 'first.inbox',
          accountId: 'account.first',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'second.inbox',
          accountId: 'account.second',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
      configuredFavoriteFolderIds: const ['first.inbox', 'second.inbox'],
      configuredMessages: const [],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    Tooltip tooltipFor(String folderId) => tester.widget<Tooltip>(
      find.descendant(
        of: find.byKey(Key('favorite-folder-$folderId')),
        matching: find.byType(Tooltip),
      ),
    );

    expect(tooltipFor('first.inbox').message, contains('first@example.org'));
    expect(tooltipFor('second.inbox').message, contains('second@example.org'));
  });

  group('combined mail views', () {
    void useLargeView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    MailAccountConfig account(String name) => MailAccountConfig(
      id: 'account.$name',
      displayName: name,
      email: '$name@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: '$name@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: '$name@example.org',
    );
    MailFolder folder(String accountName, String role, int unread) =>
        MailFolder(
          id: '$accountName.$role',
          accountId: 'account.$accountName',
          displayName: role,
          role: role,
          unreadCount: unread,
          totalCount: unread,
        );
    DemoMessage mail(
      String id,
      String mailboxId, {
      bool unread = true,
      int? receivedAtMs,
    }) => DemoMessage(
      id: id,
      accountId: 'account.${mailboxId.split('.').first}',
      mailboxId: mailboxId,
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Betreff $id',
      preview: 'Vorschau',
      body: '<p>Nachricht</p>',
      plainText: 'Nachricht',
      time: '10:00',
      unread: unread,
      receivedAtMs: receivedAtMs,
    );
    Finder listed(String id) => find.descendant(
      of: find.byType(MessageTile),
      matching: find.text('Betreff $id'),
    );
    Finder badgeIn(String key, String count) =>
        find.descendant(of: find.byKey(Key(key)), matching: find.text(count));

    RecordingMailDataSource dataSource() => RecordingMailDataSource(
      configuredAccounts: [account('work'), account('home')],
      configuredFolders: [
        folder('work', 'inbox', 2),
        folder('work', 'trash', 1),
        folder('work', 'junk', 1),
        folder('work', 'aggregate', 1),
        folder('work', 'archive', 0),
        folder('home', 'inbox', 1),
      ],
      configuredFavoriteFolderIds: const ['work.inbox'],
      configuredMessages: [
        mail('first', 'work.inbox'),
        mail('second', 'work.inbox'),
        mail('deleted', 'work.trash'),
        mail('spam', 'work.junk'),
        mail('copy', 'work.aggregate'),
        mail('filed', 'work.archive', unread: false),
        mail('home', 'home.inbox'),
      ],
    );

    testWidgets('keeps an opened mail in the unread view until moving on', (
      tester,
    ) async {
      useLargeView(tester);
      final source = dataSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();

      // Deleted mail, junk and Gmail's copies in All Mail are not waiting
      // to be read.
      expect(badgeIn('folder-virtual.unread', '3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('folder-virtual.unread')));
      await tester.pumpAndSettle();
      expect(find.byType(MessageTile), findsNWidgets(3));
      expect(listed('deleted'), findsNothing);
      expect(listed('spam'), findsNothing);
      expect(listed('copy'), findsNothing);

      await tester.tap(listed('second'));
      await tester.pumpAndSettle();
      expect(source.updatedMessages.single.id, 'second');
      expect(source.updatedMessages.single.unread, isFalse);
      expect(listed('second'), findsOneWidget, reason: 'it is being read');

      await tester.tap(listed('home'));
      await tester.pumpAndSettle();
      expect(listed('second'), findsNothing);
      expect(listed('home'), findsOneWidget);
      final selected = tester.widget<MessageTile>(
        find.ancestor(of: listed('home'), matching: find.byType(MessageTile)),
      );
      expect(selected.selected, isTrue);

      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-virtual.unread')));
      await tester.pumpAndSettle();
      expect(find.byType(MessageTile), findsOneWidget);
      expect(listed('first'), findsOneWidget);
    });

    testWidgets('lists the inboxes of every account in one view', (
      tester,
    ) async {
      useLargeView(tester);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource()));
      await tester.pumpAndSettle();

      expect(badgeIn('folder-virtual.inboxes', '3'), findsOneWidget);
      await tester.tap(find.byKey(const Key('folder-virtual.inboxes')));
      await tester.pumpAndSettle();
      expect(find.byType(MessageTile), findsNWidgets(3));
      expect(listed('home'), findsOneWidget);
      expect(listed('filed'), findsNothing);
      expect(find.text('Alle Posteingänge'), findsNWidgets(2));

      // A synchronization does not send the view back to one inbox.
      await tester.tap(find.byKey(const Key('title-sync')));
      await tester.pumpAndSettle();
      expect(find.byType(MessageTile), findsNWidgets(3));
    });

    testWidgets('lists the newest mail of any account first', (tester) async {
      useLargeView(tester);
      // Each inbox arrives newest first, one account after the other.
      final source = RecordingMailDataSource(
        configuredAccounts: [account('work'), account('home')],
        configuredFolders: [
          folder('work', 'inbox', 2),
          folder('home', 'inbox', 2),
        ],
        configuredMessages: [
          mail('work-yesterday', 'work.inbox', receivedAtMs: 2000),
          mail('work-last-week', 'work.inbox', receivedAtMs: 1000),
          mail('home-today', 'home.inbox', receivedAtMs: 3000),
          mail('home-older', 'home.inbox', receivedAtMs: 1500),
        ],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-virtual.inboxes')));
      await tester.pumpAndSettle();

      final subjects = [
        for (final tile in tester.widgetList<MessageTile>(
          find.byType(MessageTile),
        ))
          tile.message.subject,
      ];
      expect(subjects, [
        'Betreff home-today',
        'Betreff work-yesterday',
        'Betreff home-older',
        'Betreff work-last-week',
      ]);
    });

    testWidgets('names account and folder in lists that mix folders', (
      tester,
    ) async {
      useLargeView(tester);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource()));
      await tester.pumpAndSettle();
      Finder origin(String id, String text) => find.descendant(
        of: find.byKey(Key('message-origin-$id')),
        matching: find.text(text),
      );

      // One folder needs no origin on each row.
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(find.byType(MessageOriginLabel), findsNothing);

      await tester.tap(find.byKey(const Key('folder-virtual.inboxes')));
      await tester.pumpAndSettle();
      expect(origin('home', 'home · Posteingang'), findsOneWidget);
      expect(origin('first', 'work · Posteingang'), findsOneWidget);

      // A search covers every folder of the profile.
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('global-search')),
        'Betreff filed',
      );
      await tester.pumpAndSettle();
      expect(origin('filed', 'work · Archiv'), findsOneWidget);
    });
  });

  group('opening attachments', () {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Work',
      email: 'me@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'me@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'me@example.org',
    );
    MailAttachmentData file(String name) => MailAttachmentData(
      id: 'attachment.$name',
      fileName: name,
      contentType: 'application/octet-stream',
      sizeBytes: 2048,
      availableLocally: true,
    );
    RecordingMailDataSource dataSource(List<MailAttachmentData> files) =>
        RecordingMailDataSource(
          configuredAccounts: const [account],
          configuredFolders: const [
            MailFolder(
              id: 'work.inbox',
              accountId: 'account.work',
              displayName: 'Posteingang',
              role: 'inbox',
              unreadCount: 0,
              totalCount: 1,
            ),
          ],
          configuredFavoriteFolderIds: const ['work.inbox'],
          configuredMessages: [
            DemoMessage(
              id: 'with-files',
              accountId: 'account.work',
              mailboxId: 'work.inbox',
              sender: 'Anna',
              email: 'anna@example.org',
              subject: 'Unterlagen',
              preview: 'Anbei',
              body: '<p>Anbei</p>',
              plainText: 'Anbei',
              time: '10:00',
              hasAttachment: true,
              attachments: files,
            ),
          ],
        );

    late Directory viewRoot;
    late Directory forwardRoot;
    late List<Uri> launched;
    setUp(() {
      viewRoot = Directory.systemTemp.createTempSync('maicenta-view-test');
      forwardRoot = Directory.systemTemp.createTempSync('maicenta-fwd-test');
      launched = [];
      attachmentViewRoot = () async => viewRoot;
      forwardAttachmentRoot = () async => forwardRoot;
      attachmentLauncher = (uri) async {
        launched.add(uri);
        return true;
      };
    });
    tearDown(() {
      attachmentViewRoot = () async => viewRoot;
      attachmentLauncher = (_) async => false;
      if (viewRoot.existsSync()) viewRoot.deleteSync(recursive: true);
      if (forwardRoot.existsSync()) forwardRoot.deleteSync(recursive: true);
    });

    Future<void> pumpApp(
      WidgetTester tester,
      RecordingMailDataSource source,
    ) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
    }

    // Opening writes a real file; real time has to pass between frames.
    Future<void> settleOpening(WidgetTester tester) async {
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (launched.isNotEmpty &&
            find.byType(CircularProgressIndicator).evaluate().isEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();
    }

    testWidgets('a click opens the attachment in the default app', (
      tester,
    ) async {
      final source = dataSource([file('Rechnung.pdf')]);
      await pumpApp(tester, source);

      await tester.tap(
        find.byKey(const Key('message-attachment-attachment.Rechnung.pdf')),
      );
      await settleOpening(tester);

      final exported = source.exportedAttachments.single;
      expect(exported.attachmentId, 'attachment.Rechnung.pdf');
      expect(exported.destinationPath, startsWith(viewRoot.path));
      expect(exported.destinationPath, endsWith('Rechnung.pdf'));
      expect(launched, [Uri.file(exported.destinationPath)]);
    });

    testWidgets('a forward carries the attachments along', (tester) async {
      final source = dataSource([file('Angebot.pdf'), file('Plan.xlsx')]);
      await pumpApp(tester, source);

      await tester.tap(find.byKey(const Key('ribbon-action-Weiterleiten')));
      // Copying the attachments writes real folders.
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find.byKey(const Key('compose-to')).evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      expect(source.exportedAttachments.map((export) => export.attachmentId), [
        'attachment.Angebot.pdf',
        'attachment.Plan.xlsx',
      ]);
      expect(find.text('Angebot.pdf'), findsWidgets);
      expect(find.text('Plan.xlsx'), findsWidgets);

      await tester.enterText(
        find.byKey(const Key('compose-to')),
        'bob@example.org',
      );
      await tester.tap(find.byKey(const Key('compose-send')));
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (source.savedMessages.isNotEmpty && forwardRoot.listSync().isEmpty) {
          break;
        }
      }
      await tester.pumpAndSettle();

      final sent = source.sentEnvelopes.single;
      expect(sent.attachmentPaths, [
        for (final export in source.exportedAttachments) export.destinationPath,
      ]);
      expect(sent.attachmentPaths.first, startsWith(forwardRoot.path));
      expect(sent.attachmentPaths.first, endsWith('Angebot.pdf'));
      expect(sent.storedAttachmentIds, isEmpty);
      expect(source.savedMessages.single.attachmentPaths, sent.attachmentPaths);
      expect(source.savedMessages.single.retainedAttachmentIds, isEmpty);
      expect(source.sentAnswers.single?.forward, isTrue);
      // The copies are removed once the forward is sent.
      expect(forwardRoot.listSync(), isEmpty);
    });

    testWidgets('an attachment of the mail being written opens as a copy', (
      tester,
    ) async {
      final source = dataSource([file('Angebot.pdf')]);
      await pumpApp(tester, source);

      await tester.tap(find.byKey(const Key('ribbon-action-Weiterleiten')));
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (find.byKey(const Key('compose-to')).evaluate().isNotEmpty) break;
      }
      await tester.pumpAndSettle();
      final forwarded = source.exportedAttachments.single.destinationPath;
      File(forwarded).writeAsStringSync('Angebot');

      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('compose-attachment-0')),
          matching: find.byKey(const Key('compose-attachment-open')),
        ),
      );
      for (var i = 0; i < 40; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump();
        if (launched.isNotEmpty) break;
      }
      await tester.pumpAndSettle();

      final opened = launched.single.toFilePath();
      expect(opened, startsWith(viewRoot.path));
      expect(opened, endsWith('Angebot.pdf'));
      expect(File(opened).readAsStringSync(), 'Angebot');
      // The compose window stays open with the attachment in place.
      expect(find.byKey(const Key('compose-to')), findsOneWidget);
      expect(find.byKey(const Key('compose-attachment-0')), findsOneWidget);
    });

    test('copies attachments with the same name side by side', () async {
      final copies = await copyForwardedAttachments(
        [file('Scan.pdf'), file('scan.pdf'), file('Fehlt.docx')],
        (id, path) async {
          if (id == 'attachment.Fehlt.docx') throw StateError('offline');
          File(path).writeAsStringSync(id);
        },
      );
      addTearDown(copies.dispose);

      expect(
        copies.attachments.map((attachment) => attachment.path.split('/').last),
        ['Scan.pdf', 'scan (2).pdf'],
      );
      expect(copies.attachments.map((attachment) => attachment.name), [
        'Scan.pdf',
        'scan.pdf',
      ]);
      expect(copies.failed, ['Fehlt.docx']);
      final folder = File(copies.attachments.first.path).parent;
      await copies.dispose();
      expect(folder.existsSync(), isFalse);
    });

    testWidgets('a file that could run code is not opened', (tester) async {
      final source = dataSource([file('Rechnung.pdf.command')]);
      await pumpApp(tester, source);

      await tester.tap(
        find.byKey(
          const Key('message-attachment-attachment.Rechnung.pdf.command'),
        ),
      );
      await tester.pumpAndSettle();

      expect(source.exportedAttachments, isEmpty);
      expect(launched, isEmpty);
      expect(find.text('Anhang wird nicht geöffnet'), findsOneWidget);
    });

    testWidgets('the arrow menu offers opening and saving', (tester) async {
      final source = dataSource([file('Foto.jpg')]);
      await pumpApp(tester, source);

      await tester.tap(
        find.byKey(const Key('message-attachment-menu-attachment.Foto.jpg')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('attachment-action-open')), findsOneWidget);
      expect(find.byKey(const Key('attachment-action-save')), findsOneWidget);
      expect(find.text('Speichern unter …'), findsOneWidget);

      await tester.tap(find.byKey(const Key('attachment-action-open')));
      await settleOpening(tester);
      expect(launched, hasLength(1));
    });
  });

  test('recognizes attachments that could run code', () {
    expect(attachmentMayRunCode('Rechnung.pdf'), isFalse);
    expect(attachmentMayRunCode('Foto.JPG'), isFalse);
    expect(attachmentMayRunCode('Rechnung.pdf.command'), isTrue);
    expect(attachmentMayRunCode('Setup.EXE'), isTrue);
    expect(attachmentMayRunCode('installer.pkg'), isTrue);
    expect(attachmentMayRunCode('README'), isFalse);
    expect(safeAttachmentFileName('../../etc/passwd'), '_.._etc_passwd');
    expect(safeAttachmentFileName('...'), 'attachment');
    expect(safeAttachmentFileName('Bericht: Q4.pdf'), 'Bericht_ Q4.pdf');
  });

  group('replies, forwards and conversations', () {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Work',
      email: 'me@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'me@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'me@example.org',
    );
    MailFolder folder(String role, String name) => MailFolder(
      id: 'work.$role',
      accountId: 'account.work',
      displayName: name,
      role: role,
      unreadCount: 0,
      totalCount: 1,
    );
    DemoMessage mail(
      String id,
      String mailboxId, {
      String sender = 'Anna',
      bool answered = false,
    }) => DemoMessage(
      id: id,
      accountId: 'account.work',
      mailboxId: mailboxId,
      sender: sender,
      email: 'anna@example.org',
      subject: 'Plan $id',
      preview: 'Vorschau $id',
      body: '<p>Nachricht $id</p>',
      plainText: 'Nachricht $id',
      time: '10:00',
      answered: answered,
    );

    RecordingMailDataSource dataSource(List<DemoMessage> messages) =>
        RecordingMailDataSource(
          configuredAccounts: const [account],
          configuredFolders: [
            folder('inbox', 'Posteingang'),
            folder('sent', 'Gesendet'),
          ],
          configuredFavoriteFolderIds: const ['work.inbox', 'work.sent'],
          configuredMessages: messages,
        );

    void useLargeView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('a reply marks the original and keeps its Message-ID', (
      tester,
    ) async {
      useLargeView(tester);
      final source = dataSource([mail('question', 'work.inbox')]);
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('message-answered-question')), findsNothing);

      await tester.tap(find.byKey(const Key('reading-reply')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('compose-send')));
      await tester.pumpAndSettle();

      expect(source.sentAnswers.single?.messageId, 'question');
      expect(source.sentAnswers.single?.forward, isFalse);
      expect(
        source.savedSentAs.single?.internetMessageId,
        '<sent.1@example.org>',
      );
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('message-answered-question')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('message-forwarded-question')), findsNothing);
    });

    testWidgets('a forward is marked with the forward arrow', (tester) async {
      useLargeView(tester);
      final source = dataSource([mail('report', 'work.inbox')]);
      source.sentCopyNotice = 'Kopie nicht abgelegt.';
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ribbon-action-Weiterleiten')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('compose-to')),
        'bob@example.org',
      );
      await tester.tap(find.byKey(const Key('compose-send')));
      await tester.pump();
      for (var i = 0; i < 20; i++) {
        if (find
            .textContaining('Kopie nicht abgelegt.')
            .evaluate()
            .isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.textContaining('Kopie nicht abgelegt.'), findsWidgets);
      await tester.pumpAndSettle();

      expect(source.sentAnswers.single?.forward, isTrue);
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('message-forwarded-report')), findsOneWidget);
    });

    for (final forward in [false, true]) {
      final action = forward ? 'Weiterleiten' : 'Antworten';
      testWidgets('$action keeps formatting, links and images', (tester) async {
        useLargeView(tester);
        final logo = composeImageDataUri(
          'image/png',
          Uint8List.fromList([
            0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, //
            0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1,
          ]),
        );
        final source = dataSource([
          DemoMessage(
            id: 'signed',
            accountId: 'account.work',
            mailboxId: 'work.inbox',
            sender: 'Anna',
            email: 'anna@example.org',
            subject: 'Angebot',
            preview: 'Beste Grüße',
            body:
                '<p>Beste Grüße</p><p><b>Anna Muster</b><br>'
                '<img src="$logo" width="120"><br>'
                '<a href="mailto:anna@example.org">anna@example.org</a></p>'
                '<table><tr><td>Tarif</td><td>Beitrag</td></tr></table>',
            plainText:
                'Beste Grüße\n\nAnna Muster\n\n'
                'anna@example.org (mailto:anna@example.org)',
            time: '09:00',
          ),
        ]);
        await tester.pumpWidget(MaicentaApp(mailDataSource: source));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('folder-work.inbox')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('ribbon-action-$action')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('compose-inline-image')), findsOneWidget);
        // Only a forward passes the table on in place of the original.
        expect(
          find.textContaining('Bilder aus dem Web und Tabellen'),
          forward ? findsWidgets : findsNothing,
        );
        await tester.enterText(
          find.byKey(const Key('compose-to')),
          'bob@example.org',
        );
        await tester.tap(find.byKey(const Key('compose-send')));
        await tester.pumpAndSettle();

        final sent = source.sentEnvelopes.single;
        expect(sent.htmlText, contains('<strong>Anna Muster</strong>'));
        expect(
          sent.htmlText,
          contains('<a href="mailto:anna@example.org">anna@example.org</a>'),
        );
        expect(sent.htmlText, contains('width="120"'));
        expect(sent.htmlText, contains('src="cid:image-1.'));
        expect(sent.htmlText, isNot(contains('(mailto:')));
        expect(
          sent.htmlText.replaceAll(RegExp('<[^>]*>'), ''),
          contains('Betreff: Angebot'),
        );
      });
    }

    testWidgets('shows earlier and later messages of the conversation', (
      tester,
    ) async {
      useLargeView(tester);
      final question = mail('question', 'work.inbox');
      final answer = mail(
        'answer',
        'work.sent',
        sender: 'Ich',
        answered: false,
      );
      final followUp = mail('follow-up', 'work.inbox', sender: 'Bob');
      final source = dataSource([question]);
      source.conversations['question'] = [question, answer, followUp];
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();

      expect(source.conversationRequests, contains('question'));
      expect(find.text('Konversation (3)'), findsOneWidget);
      expect(find.byKey(const Key('conversation-list')), findsNothing);
      await tester.tap(find.byKey(const Key('conversation-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conversation-list')), findsOneWidget);
      expect(find.text('Anna · Diese Nachricht'), findsOneWidget);
      expect(
        find.byKey(const Key('conversation-open-question')),
        findsNothing,
        reason: 'the shown message is not opened again',
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('conversation-list')),
          matching: find.text('Gesendet'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('conversation-open-follow-up')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('floating-window-close')), findsWidgets);
      expect(find.text('Plan follow-up'), findsWidgets);
      await tester.tap(find.byKey(const Key('floating-window-close')).last);
      await tester.pumpAndSettle();
    });

    testWidgets('hides the conversation of a message that stands alone', (
      tester,
    ) async {
      useLargeView(tester);
      final source = dataSource([mail('single', 'work.inbox')]);
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('conversation-toggle')), findsNothing);
    });
  });

  group('mail rules', () {
    void useLargeView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'me@work.example',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'me@work.example',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'me@work.example',
    );
    const folders = [
      MailFolder(
        id: 'work.inbox',
        accountId: 'account.work',
        displayName: 'INBOX',
        role: 'inbox',
        unreadCount: 1,
        totalCount: 1,
      ),
      MailFolder(
        id: 'work.invoices',
        accountId: 'account.work',
        displayName: 'Rechnungen',
        role: 'custom',
        unreadCount: 0,
        totalCount: 0,
      ),
    ];
    const invoice = DemoMessage(
      id: 'mail.invoice',
      accountId: 'account.work',
      mailboxId: 'work.inbox',
      sender: 'Stadtwerke',
      email: 'billing@stadtwerke.example',
      subject: 'Ihre Rechnung',
      preview: 'Vorschau',
      body: '<p>Rechnung</p>',
      plainText: 'Rechnung',
      time: '10:00',
      unread: true,
    );

    RecordingMailDataSource dataSource() => RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: folders,
      configuredFavoriteFolderIds: const ['work.inbox'],
      configuredMessages: const [invoice],
    );

    Future<void> typeValue(WidgetTester tester, Key key, String value) async {
      await tester.enterText(find.byKey(key), value);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('creates a rule with conditions, an exception and actions', (
      tester,
    ) async {
      useLargeView(tester);
      final source = dataSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ribbon-action-Regeln')));
      await tester.pumpAndSettle();
      expect(
        find.text('Noch keine Regeln.\nLege links eine neue Regel an.'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('rules-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('rule-name')), 'Rechnungen');

      // Saving without an action names the problem.
      await tester.tap(find.byKey(const Key('rules-save')));
      await tester.pumpAndSettle();
      expect(find.text('Füge mindestens eine Aktion hinzu.'), findsOneWidget);
      expect(source.storedRules, isEmpty);

      await tester.tap(find.byKey(const Key('rule-add-condition')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-condition-subject')));
      await tester.pumpAndSettle();
      await typeValue(tester, const Key('rule-condition-0-values'), 'Rechnung');
      await tester.tap(find.byKey(const Key('rule-condition-0-match')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('enthält das Wort').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-condition')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-condition-attachment')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rule-add-exception')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-condition-subject')));
      await tester.pumpAndSettle();
      // Typed text counts even before Enter.
      await tester.enterText(
        find.byKey(const Key('rule-exception-0-values')),
        'Mahnung',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rule-add-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-action-move')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-action-move-folder')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('rule-action-move-folder-work.invoices')).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-action-mark_read')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(const Key('rule-stop-processing')),
        100,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('rule-editor')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.byKey(const Key('rule-stop-processing')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('rules-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('rules-save')), findsNothing);
      final rule = source.storedRules.single;
      expect(rule.name, 'Rechnungen');
      expect(rule.accountId, 'account.work', reason: 'the only account');
      expect(rule.conditions, const [
        RuleCondition.text(
          RuleField.subject,
          matching: TextMatch.word,
          values: ['Rechnung'],
        ),
        RuleCondition(kind: RuleConditionKind.attachment),
      ]);
      expect(rule.exceptions, const [
        RuleCondition.text(RuleField.subject, values: ['Mahnung']),
      ]);
      expect(rule.actions, const [
        RuleAction(kind: RuleActionKind.move, mailboxId: 'work.invoices'),
        RuleAction(kind: RuleActionKind.markRead),
      ]);
      expect(rule.stopProcessing, isTrue);
      expect(rule.enabled, isTrue);
    });

    testWidgets('creates a rule from a mail and runs it now', (tester) async {
      useLargeView(tester);
      final source = dataSource()
        ..ruleRunResult = const MailRuleRunResult(matched: 1, changed: 1);
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')).first);
      await tester.pumpAndSettle();

      await tester.tapAt(
        tester.getCenter(find.byType(MessageTile).first),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mail-context-createRule')));
      await tester.pumpAndSettle();
      expect(find.text('Mails von Stadtwerke'), findsWidgets);
      expect(find.text('billing@stadtwerke.example'), findsOneWidget);

      await tester.tap(find.byKey(const Key('rule-add-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('rule-add-action-forward')));
      await tester.pumpAndSettle();
      await typeValue(
        tester,
        const Key('rule-action-forward-addresses'),
        'archiv@example.org',
      );
      await tester.tap(find.byKey(const Key('rule-run-now')));
      await tester.pumpAndSettle();

      final rule = source.storedRules.single;
      expect(rule.conditions.single.values, ['billing@stadtwerke.example']);
      expect(rule.conditions.single.matching, TextMatch.equals);
      expect(rule.actions.single.addresses, ['archiv@example.org']);
      expect(source.ruleRuns.single.$1, 'work.inbox');
      expect(source.ruleRuns.single.$2, [rule.id]);
      expect(source.ruleRuns.single.$3, isTrue, reason: 'counts first');
      expect(find.text('1 Mail passt.'), findsOneWidget);
      expect(
        find.text('Passende Mails werden auch weitergeleitet.'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('rule-run-apply')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(source.ruleRuns.last.$3, isFalse);
      expect(find.text('Regel auf 1 Mail angewendet'), findsOneWidget);
    });
  });

  group('reading pane recipients', () {
    const account = MailAccountConfig(
      id: 'account.web',
      displayName: 'web.de',
      email: 'timm@web.example',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'timm@web.example',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'timm@web.example',
    );
    const invoice = DemoMessage(
      id: 'mail.invoice',
      accountId: 'account.web',
      mailboxId: 'web.inbox',
      sender: 'Rechnungsstelle',
      email: 'noreply@billing.example',
      subject: 'Ihre Rechnung',
      preview: 'Rechnung',
      body: '<p>Rechnung</p>',
      time: '10:00',
      toRecipients: 'Beckmann, Timm <TIMM@web.example>',
      ccRecipients: 'Buchhaltung <buchhaltung@example.org>',
    );
    l10n() => lookupAppLocalizations(const Locale('de'));

    testWidgets('names the own address and shows all recipients on click', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaicentaApp(
          mailDataSource: RecordingMailDataSource(
            configuredAccounts: const [account],
            configuredFolders: const [
              MailFolder(
                id: 'web.inbox',
                accountId: 'account.web',
                displayName: 'INBOX',
                role: 'inbox',
                unreadCount: 0,
                totalCount: 1,
              ),
            ],
            configuredFavoriteFolderIds: const [],
            configuredMessages: const [invoice],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-web.inbox')).first);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'noreply@billing.example  ·  an mich (TIMM@web.example), Buchhaltung',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('reading-recipients-details')), findsNothing);

      await tester.tap(find.byKey(const Key('reading-recipients-toggle')));
      await tester.pumpAndSettle();
      final details = find.byKey(const Key('reading-recipients-details'));
      expect(details, findsOneWidget);
      expect(
        find.descendant(
          of: details,
          matching: find.text('Beckmann, Timm <TIMM@web.example>'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('Cc')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: details, matching: find.text('Bcc')),
        findsNothing,
        reason: 'empty address fields are left out',
      );
    });

    test('keeps commas inside display names', () {
      expect(
        parseRecipientList(
          'Beckmann, Timm <timm@example.org>; anna@example.org',
        ),
        ['Beckmann, Timm <timm@example.org>', 'anna@example.org'],
      );
      expect(parseRecipientList('anna@example.org, bob'), [
        'anna@example.org',
        'bob',
      ]);
    });

    test('summarizes many recipients and unknown ones', () {
      const many = DemoMessage(
        id: 'mail.many',
        mailboxId: 'web.inbox',
        sender: 'Team',
        email: 'team@example.org',
        subject: 'Hallo',
        preview: '',
        body: '',
        time: '10:00',
        toRecipients:
            'Anna <anna@example.org>, bob@example.org, timm@web.example, '
            'carla@example.org',
      );
      expect(
        recipientSummary(l10n(), many, account),
        'mich (timm@web.example), Anna +2',
      );
      expect(
        recipientSummary(l10n(), invoice.copyWith(), null),
        'Beckmann, Timm, Buchhaltung',
      );
      const undisclosed = DemoMessage(
        id: 'mail.bcc',
        mailboxId: 'web.inbox',
        sender: 'Newsletter',
        email: 'news@example.org',
        subject: 'News',
        preview: '',
        body: '',
        time: '10:00',
      );
      expect(
        recipientSummary(l10n(), undisclosed, account),
        'mich (timm@web.example)',
      );
      expect(
        recipientSummary(l10n(), undisclosed, null),
        'unbekannte Empfänger',
      );
    });
  });

  group('resizable panes', () {
    Future<RecordingMailDataSource> pumpWorkspace(
      WidgetTester tester, {
      MailPaneWidths? saved,
    }) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dataSource = RecordingMailDataSource(configuredPaneWidths: saved);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      return dataSource;
    }

    double width(WidgetTester tester, Type type) =>
        tester.getSize(find.byType(type)).width;

    testWidgets('dragging a divider resizes the panes and remembers it', (
      tester,
    ) async {
      final dataSource = await pumpWorkspace(tester);
      expect(width(tester, MessageList), 355);
      final readingBefore = width(tester, ReadingPane);

      await tester.drag(
        find.byKey(const Key('message-list-resize')),
        const Offset(120, 0),
      );
      await tester.pumpAndSettle();
      expect(width(tester, MessageList), closeTo(475, 1));
      expect(width(tester, ReadingPane), closeTo(readingBefore - 120, 1));

      await tester.drag(
        find.byKey(const Key('folder-pane-resize')),
        const Offset(-60, 0),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('classic-folder-pane'))).width,
        closeTo(184, 1),
      );
      expect(dataSource.paneWidthSaves, hasLength(2));
      expect(dataSource.paneWidthSaves.last.folderPane, closeTo(184, 1));
      expect(dataSource.paneWidthSaves.last.messageList, closeTo(475, 1));

      // A double click restores the default widths.
      final handle = find.byKey(const Key('message-list-resize'));
      await tester.tap(handle);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(width(tester, MessageList), 355);
      expect(dataSource.paneWidthSaves.last.messageList, 355);
    });

    testWidgets('the narrowest panes still lay out cleanly', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dataSource = RecordingMailDataSource(
        configuredAccounts: const [
          MailAccountConfig(
            id: 'account.long',
            displayName: 'Ein sehr langer Kontoname für die Ordnerleiste',
            email: 'jemand.mit.langer.adresse@example.org',
            imapHost: 'imap.example.org',
            imapPort: 993,
            imapSecurity: 'tls',
            imapUsername: 'jemand.mit.langer.adresse@example.org',
            smtpHost: 'smtp.example.org',
            smtpPort: 587,
            smtpSecurity: 'starttls',
            smtpUsername: 'jemand.mit.langer.adresse@example.org',
          ),
        ],
        configuredPaneWidths: const MailPaneWidths(
          folderPane: 0,
          messageList: 0,
        ),
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byKey(const Key('classic-folder-pane'))).width,
        PaneLimits.minFolderPane,
      );
      expect(width(tester, MessageList), PaneLimits.minMessageList);
      expect(tester.takeException(), isNull);
    });

    testWidgets('saved widths are used on start and fit the window', (
      tester,
    ) async {
      await pumpWorkspace(
        tester,
        saved: const MailPaneWidths(folderPane: 300, messageList: 2000),
      );
      expect(
        tester.getSize(find.byKey(const Key('classic-folder-pane'))).width,
        300,
      );
      // Too wide for the window: the reading pane keeps its minimum.
      expect(width(tester, ReadingPane), closeTo(PaneLimits.minReadingPane, 1));
    });
  });

  group('folder context menu', () {
    DemoMessage mail(String id, String mailboxId) => DemoMessage(
      id: id,
      mailboxId: mailboxId,
      sender: 'Absender $id',
      email: 'sender@example.org',
      subject: 'Betreff $id',
      preview: '',
      body: '<p>$id</p>',
      time: '10:00',
    );

    RecordingMailDataSource trashSource() => RecordingMailDataSource(
      configuredFolders: const [
        MailFolder(
          id: 'personal.inbox',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 1,
        ),
        MailFolder(
          id: 'personal.trash',
          displayName: 'Papierkorb',
          role: 'trash',
          unreadCount: 1,
          totalCount: 2,
        ),
      ],
      configuredFavoriteFolderIds: const [],
      configuredMessages: [
        mail('keep', 'personal.inbox'),
        mail('old', 'personal.trash'),
        mail('older', 'personal.trash'),
      ],
    );

    Future<RecordingMailDataSource> pumpWorkspace(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dataSource = trashSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      return dataSource;
    }

    Finder row(String id) => find.descendant(
      of: find.byType(MessageTile),
      matching: find.text('Betreff $id'),
    );

    Future<void> rightClick(WidgetTester tester, String folderId) async {
      await tester.tapAt(
        tester.getCenter(find.byKey(Key('folder-$folderId')).first),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('only trash and junk offer to empty the folder', (
      tester,
    ) async {
      await pumpWorkspace(tester);
      await rightClick(tester, 'personal.inbox');
      expect(find.byKey(const Key('folder-context-markAllRead')), findsOne);
      expect(find.byKey(const Key('folder-context-newFolder')), findsOne);
      expect(find.byKey(const Key('folder-context-empty')), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await rightClick(tester, 'personal.trash');
      expect(find.byKey(const Key('folder-context-empty')), findsOne);
      expect(find.text('Ordner leeren'), findsOne);
    });

    testWidgets('Outlook purge confirmation limits deletion to cached mail', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = RecordingMailDataSource(
        configuredAccounts: const [
          MailAccountConfig(
            id: 'outlook',
            provider: 'microsoft_graph',
            displayName: 'Outlook',
            email: 'outlook@example.org',
            imapHost: '',
            imapPort: 0,
            imapSecurity: '',
            imapUsername: '',
            smtpHost: '',
            smtpPort: 0,
            smtpSecurity: '',
            smtpUsername: '',
          ),
        ],
        configuredFolders: const [
          MailFolder(
            id: 'outlook.trash',
            accountId: 'outlook',
            displayName: 'Papierkorb',
            role: 'trash',
            unreadCount: 0,
            totalCount: 20,
          ),
        ],
        configuredFavoriteFolderIds: const [],
        configuredMessages: [mail('old', 'outlook.trash')],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await rightClick(tester, 'outlook.trash');
      await tester.tap(find.byKey(const Key('folder-context-empty')));
      await tester.pumpAndSettle();
      expect(find.textContaining('bereits auf diesem Gerät'), findsOne);
      expect(find.textContaining('noch in diesem Ordner'), findsOne);
      expect(
        find.textContaining('20 Nachrichten werden endgültig'),
        findsNothing,
      );
      expect(source.emptiedFolders, isEmpty);
    });

    testWidgets('deleting a mail in the trash removes it for good', (
      tester,
    ) async {
      final dataSource = await pumpWorkspace(tester);
      await tester.tap(find.byKey(const Key('folder-personal.trash')).first);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('message-trash-old')));
      await tester.pumpAndSettle();
      expect(find.text('Endgültig löschen?'), findsOne);
      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(dataSource.permanentlyDeleted, isEmpty);
      expect(row('old'), findsOne);

      // The context menu offers the same, in red.
      await tester.tapAt(
        tester.getCenter(row('old')),
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('mail-context-delete')),
          matching: find.text('Endgültig löschen'),
        ),
        findsOne,
      );
      await tester.tap(find.byKey(const Key('mail-context-delete')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-delete-for-good')));
      await tester.pumpAndSettle();

      expect(dataSource.permanentlyDeleted, ['old']);
      expect(row('old'), findsNothing);
      expect(row('older'), findsOne);
      expect(find.text('„Betreff old“ wurde endgültig gelöscht.'), findsOne);
    });

    testWidgets('emptying the trash asks first and removes its mails', (
      tester,
    ) async {
      final dataSource = await pumpWorkspace(tester);
      await tester.tap(find.byKey(const Key('folder-personal.trash')).first);
      await tester.pumpAndSettle();
      expect(row('old'), findsOne);

      await rightClick(tester, 'personal.trash');
      await tester.tap(find.byKey(const Key('folder-context-empty')));
      await tester.pumpAndSettle();
      expect(find.text('„Papierkorb“ leeren?'), findsOne);
      expect(find.textContaining('2 Nachrichten werden endgültig'), findsOne);

      await tester.tap(find.text('Abbrechen'));
      await tester.pumpAndSettle();
      expect(dataSource.emptiedFolders, isEmpty);
      expect(row('old'), findsOne);

      await rightClick(tester, 'personal.trash');
      await tester.tap(find.byKey(const Key('folder-context-empty')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-empty-folder')));
      await tester.pumpAndSettle();

      expect(dataSource.emptiedFolders, ['personal.trash']);
      expect(row('old'), findsNothing);
      expect(row('older'), findsNothing);
      expect(
        find.text('2 Nachrichten aus „Papierkorb“ wurden gelöscht.'),
        findsOne,
      );

      await tester.tap(find.byKey(const Key('folder-personal.inbox')).first);
      await tester.pumpAndSettle();
      expect(row('keep'), findsOne);
    });
  });

  group('message sizes', () {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'work@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'work@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'work@example.org',
    );
    DemoMessage mail(String id, String mailboxId, int? size) => DemoMessage(
      id: id,
      accountId: 'account.work',
      mailboxId: mailboxId,
      sender: 'Absender $id',
      email: 'sender@example.org',
      subject: 'Betreff $id',
      preview: '',
      body: '<p>$id</p>',
      time: '10:00',
      sizeBytes: size,
    );
    final small = mail('small', 'work.inbox', 2000);
    final recent = mail('recent', 'work.inbox', null);
    final medium = mail('medium', 'work.inbox', 400000);
    final huge = mail('huge', 'work.archive', 25000000);

    RecordingMailDataSource sizesSource() => RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: const [
        MailFolder(
          id: 'work.inbox',
          accountId: 'account.work',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 3,
        ),
        MailFolder(
          id: 'work.archive',
          accountId: 'account.work',
          displayName: 'Archiv',
          role: 'archive',
          unreadCount: 0,
          totalCount: 1,
        ),
      ],
      configuredFavoriteFolderIds: const [],
      // The snapshot holds only the newest messages; the largest ones are
      // loaded from the profile when the list is ordered by size.
      configuredMessages: [small, recent],
      configuredMailboxPage: [huge, medium, small, recent],
    );

    double rowTop(WidgetTester tester, String id) => tester
        .getTopLeft(
          find.descendant(
            of: find.byType(MessageTile),
            matching: find.text('Betreff $id'),
          ),
        )
        .dy;

    late RecordingMailDataSource dataSource;
    setUp(() => dataSource = sizesSource());

    Future<void> pumpWorkspace(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
    }

    testWidgets('sorting by size loads the largest mails of the folder', (
      tester,
    ) async {
      await pumpWorkspace(tester);
      await tester.tap(find.byKey(const Key('folder-work.inbox')).first);
      await tester.pumpAndSettle();
      expect(find.byType(MessageSizeBadge), findsNothing);

      await tester.tap(find.byKey(const Key('mail-sort')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('mail-sort-size')));
      await tester.pumpAndSettle();

      expect(dataSource.largestRequests, [('account.work', 'work.inbox', 0)]);
      expect(find.text('Größe (größte zuerst)'), findsOneWidget);
      expect(rowTop(tester, 'medium'), lessThan(rowTop(tester, 'small')));
      expect(rowTop(tester, 'small'), lessThan(rowTop(tester, 'recent')));
      expect(find.text('390.6 KB'), findsOneWidget);
      expect(find.text('–'), findsOneWidget, reason: 'unknown size');
      expect(
        find.text('Betreff huge'),
        findsNothing,
        reason: 'mails of other folders stay out',
      );
    });

    testWidgets('the account menu lists its largest mails of every folder', (
      tester,
    ) async {
      await pumpWorkspace(tester);
      await tester.tap(find.byKey(const Key('account-menu-account.work')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account-largest-account.work')));
      await tester.pumpAndSettle();

      expect(dataSource.largestRequests, [('account.work', null, 0)]);
      expect(find.text('Größte E-Mails · Arbeit'), findsOneWidget);
      expect(find.byKey(const Key('mail-sort')), findsNothing);
      expect(rowTop(tester, 'huge'), lessThan(rowTop(tester, 'medium')));
      expect(rowTop(tester, 'medium'), lessThan(rowTop(tester, 'small')));
      expect(find.text('23.8 MB'), findsOneWidget);

      // Going back to a folder restores the date order without sizes.
      await tester.tap(find.byKey(const Key('folder-work.inbox')).first);
      await tester.pumpAndSettle();
      expect(find.byType(MessageSizeBadge), findsNothing);
      expect(find.byKey(const Key('mail-sort')), findsOneWidget);
    });
  });

  group('spaces', () {
    const workAccount = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'work@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'work@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'work@example.org',
    );
    const homeAccount = MailAccountConfig(
      id: 'account.home',
      displayName: 'Wohnungen',
      email: 'home@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'home@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'home@example.org',
    );
    const workSpace = WorkspaceSpace(
      id: 'space.work',
      name: 'Job',
      color: 2,
      accountIds: ['account.work'],
    );

    RecordingMailDataSource spacesSource({
      List<WorkspaceSpace> spaces = const [workSpace],
      String? activeSpaceId,
      List<String> accountOrderIds = const [],
      bool failAccountOrder = false,
    }) => RecordingMailDataSource(
      configuredAccountOrderIds: accountOrderIds,
      failAccountOrder: failAccountOrder,
      configuredAccounts: const [workAccount, homeAccount],
      configuredFolders: const [
        MailFolder(
          id: 'work.inbox',
          accountId: 'account.work',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 1,
        ),
        MailFolder(
          id: 'home.inbox',
          accountId: 'account.home',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 1,
        ),
      ],
      configuredFavoriteFolderIds: const ['work.inbox', 'home.inbox'],
      configuredMessages: const [
        DemoMessage(
          id: 'mail.work',
          accountId: 'account.work',
          mailboxId: 'work.inbox',
          sender: 'Chefin',
          email: 'boss@example.org',
          subject: 'Quartalsplanung',
          preview: 'Planung',
          body: '<p>Planung</p>',
          time: '10:00',
          flagged: true,
        ),
        DemoMessage(
          id: 'mail.home',
          accountId: 'account.home',
          mailboxId: 'home.inbox',
          sender: 'Hausverwaltung',
          email: 'haus@example.org',
          subject: 'Nebenkostenabrechnung',
          preview: 'Abrechnung',
          body: '<p>Abrechnung</p>',
          time: '09:00',
          flagged: true,
        ),
      ],
      configuredCollections: const [
        WorkspaceCollection(
          id: 'dav.home.cal',
          accountId: 'dav.home',
          kind: CollectionKind.calendar,
          name: 'Mietertermine',
          color: '#FF8800',
        ),
      ],
      configuredSpaces: spaces,
      configuredActiveSpaceId: activeSpaceId,
    );

    void useLargeView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    Future<void> chooseSpace(WidgetTester tester, String optionKey) async {
      await tester.tap(find.byKey(const Key('space-switcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key(optionKey)));
      await tester.pumpAndSettle();
    }

    /// The account headings from top to bottom.
    List<String> shownAccounts(WidgetTester tester) {
      final shown = <(double, String)>[
        for (final id in ['personal', 'account.work', 'account.home'])
          if (find.byKey(Key('group-toggle-$id')).evaluate().isNotEmpty)
            (tester.getTopLeft(find.byKey(Key('group-toggle-$id'))).dy, id),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      return [for (final (_, id) in shown) id];
    }

    Future<void> dragAccount(WidgetTester tester, String id, String to) async {
      final start = tester.getCenter(find.byKey(Key('group-toggle-$id')));
      final end = tester.getCenter(find.byKey(Key('group-toggle-$to')));
      await tester.dragFrom(start, end - start);
      await tester.pumpAndSettle();
    }

    testWidgets('accounts are rearranged by dragging their headings', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      expect(shownAccounts(tester), [
        'personal',
        'account.work',
        'account.home',
      ]);

      // Upwards lands above the target, downwards below it.
      await dragAccount(tester, 'account.home', 'account.work');
      expect(shownAccounts(tester), [
        'personal',
        'account.home',
        'account.work',
      ]);
      await dragAccount(tester, 'personal', 'account.work');
      expect(shownAccounts(tester), [
        'account.home',
        'account.work',
        'personal',
      ]);
      expect(dataSource.accountOrderSaves, [
        ['personal', 'account.home', 'account.work'],
        ['account.home', 'account.work', 'personal'],
      ]);
      expect(dataSource.favoriteFolderSaves, isEmpty);
      expect(dataSource.folderOrderSaves, isEmpty);
    });

    testWidgets('the account menu moves an account up and down', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource(
        accountOrderIds: const ['account.home', 'personal', 'account.work'],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      expect(shownAccounts(tester), [
        'account.home',
        'personal',
        'account.work',
      ]);

      Future<void> openMenu(String id) async {
        await tester.tap(find.byKey(Key('account-menu-$id')));
        await tester.pumpAndSettle();
      }

      bool enabled(String key) =>
          tester.widget<PopupMenuItem<String>>(find.byKey(Key(key))).enabled;

      await openMenu('account.home');
      expect(enabled('account-up-account.home'), isFalse);
      await tester.tap(find.byKey(const Key('account-down-account.home')));
      await tester.pumpAndSettle();
      expect(shownAccounts(tester), [
        'personal',
        'account.home',
        'account.work',
      ]);

      await openMenu('account.work');
      expect(enabled('account-down-account.work'), isFalse);
      await tester.tap(find.byKey(const Key('account-up-account.work')));
      await tester.pumpAndSettle();
      expect(shownAccounts(tester), [
        'personal',
        'account.work',
        'account.home',
      ]);
      expect(dataSource.accountOrderSaves, hasLength(2));
    });

    testWidgets('an account order that cannot be saved is taken back', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource(failAccountOrder: true);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      await dragAccount(tester, 'account.home', 'personal');
      expect(dataSource.accountOrderSaves, hasLength(1));
      expect(shownAccounts(tester), [
        'personal',
        'account.work',
        'account.home',
      ]);
    });

    testWidgets('a space shows only the mail and calendars of its accounts', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('folder-home.inbox')), findsOneWidget);
      await tester.tap(find.byKey(const Key('folder-virtual.flagged')));
      await tester.pumpAndSettle();
      expect(find.text('Quartalsplanung'), findsWidgets);
      expect(find.text('Nebenkostenabrechnung'), findsWidgets);

      await chooseSpace(tester, 'space-option-space.work');
      expect(dataSource.activeSpaceSaves, ['space.work']);
      expect(find.byKey(const Key('folder-work.inbox')), findsOneWidget);
      expect(find.byKey(const Key('folder-home.inbox')), findsNothing);
      expect(find.byKey(const Key('favorite-folder-home.inbox')), findsNothing);
      expect(find.text('Quartalsplanung'), findsWidgets);
      expect(find.text('Nebenkostenabrechnung'), findsNothing);
      expect(
        find.descendant(
          of: find.byKey(const Key('space-switcher')),
          matching: find.text('Job'),
        ),
        findsOneWidget,
      );

      // Calendars follow their account: neither the local calendar nor the
      // other account's calendar belongs to this space.
      await tester.tap(find.byKey(const Key('module-Kalender')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calendar-personal-toggle')), findsNothing);
      expect(
        find.byKey(const Key('collection-toggle-dav.home.cal')),
        findsNothing,
      );

      await chooseSpace(tester, 'space-option-all');
      expect(dataSource.activeSpaceSaves, ['space.work', null]);
      expect(find.byKey(const Key('calendar-personal-toggle')), findsOneWidget);
      expect(
        find.byKey(const Key('collection-toggle-dav.home.cal')),
        findsOneWidget,
      );
    });

    testWidgets('conversation follows the area and ignores a late All result', (
      tester,
    ) async {
      useLargeView(tester);
      const both = WorkspaceSpace(
        id: 'space.both',
        name: 'Beide',
        accountIds: ['account.work', 'account.home'],
      );
      final source = spacesSource(spaces: const [workSpace, both]);
      final work = source.messages.firstWhere((mail) => mail.id == 'mail.work');
      final home = source.messages.firstWhere((mail) => mail.id == 'mail.home');
      const reply = DemoMessage(
        id: 'mail.work.reply',
        accountId: 'account.work',
        mailboxId: 'work.inbox',
        sender: 'Kollege',
        email: 'colleague@example.org',
        subject: 'Re: Quartalsplanung',
        preview: 'Planung',
        body: '<p>Antwort</p>',
        time: '10:01',
      );
      source.conversations[work.id] = [work, home, reply];
      final pendingAll = Completer<void>();
      source.unscopedConversationGate = pendingAll;

      await tester.pumpWidget(MaicentaApp(mailDataSource: source));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.inbox')));
      await tester.pumpAndSettle();
      expect(source.conversationScopes, contains(null));

      await chooseSpace(tester, 'space-option-space.work');
      expect(source.conversationScopes.last, ['account.work']);
      expect(find.text('Konversation (2)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('conversation-toggle')));
      await tester.pumpAndSettle();
      pendingAll.complete();
      await tester.pumpAndSettle();
      expect(find.text('Konversation (2)'), findsOneWidget);
      expect(
        find.byKey(const Key('conversation-open-mail.home')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('conversation-open-mail.work.reply')),
        findsOneWidget,
      );

      await chooseSpace(tester, 'space-option-space.both');
      expect(source.conversationScopes.last, ['account.work', 'account.home']);
      expect(find.text('Konversation (3)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('conversation-toggle')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('conversation-open-mail.home')),
        findsOneWidget,
      );

      await chooseSpace(tester, 'space-option-all');
      expect(source.conversationScopes.last, isNull);
      expect(find.text('Konversation (3)'), findsOneWidget);
    });

    testWidgets('a space without mail folders never dispatches a search', (
      tester,
    ) async {
      useLargeView(tester);
      const emptySpace = WorkspaceSpace(
        id: 'space.calendar',
        name: 'Calendar',
        color: 2,
        accountIds: ['dav.home'],
      );
      final dataSource = spacesSource(
        spaces: const [workSpace, emptySpace],
        activeSpaceId: 'space.calendar',
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('global-search')),
        'synthetic private',
      );
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
      expect(dataSource.searchCalls, 0);
      expect(dataSource.serverSearchQueries, isEmpty);
      expect(find.text('Keine Nachrichten gefunden'), findsOneWidget);
    });

    testWidgets(
      'changing spaces cancels a delayed search instead of sending its words to the new accounts',
      (tester) async {
        useLargeView(tester);
        final dataSource = spacesSource(activeSpaceId: 'space.home');
        await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('global-search')),
          'synthetic private',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump();
        expect(dataSource.searchCalls, 1);
        expect(dataSource.serverSearchQueries, isEmpty);
        await tester.tap(find.byKey(const Key('space-switcher')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const Key('space-option-space.work')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(dataSource.serverSearchQueries, isEmpty);
        expect(find.text('synthetic private'), findsNothing);
        await tester.enterText(
          find.byKey(const Key('global-search')),
          'synthetic work',
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(dataSource.serverSearchQueries, ['synthetic work']);
        expect(dataSource.serverSearchScopes, [
          {'work.inbox'},
        ]);
      },
    );

    testWidgets('opens the saved space and leaves a folder outside it', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource(activeSpaceId: 'space.work');
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('folder-home.inbox')), findsNothing);
      expect(find.byKey(const Key('folder-work.inbox')), findsOneWidget);
    });

    testWidgets('creates a space and assigns accounts in the dialog', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource(spaces: const []);
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      await chooseSpace(tester, 'space-manage');
      expect(find.byKey(const Key('spaces-add')), findsOneWidget);
      await tester.tap(find.byKey(const Key('spaces-add')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('space-name')), 'Wohnungen');
      await tester.tap(find.byKey(const Key('space-account-account.home')));
      await tester.tap(find.byKey(const Key('space-color-3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('spaces-save')));
      await tester.pumpAndSettle();

      final saved = dataSource.spaceSaves.single.single;
      expect(saved.name, 'Wohnungen');
      expect(saved.color, 3);
      expect(saved.accountIds, ['account.home']);

      await chooseSpace(tester, 'space-option-${saved.id}');
      expect(find.byKey(const Key('folder-home.inbox')), findsOneWidget);
      expect(find.byKey(const Key('folder-work.inbox')), findsNothing);
    });

    testWidgets('refuses a space without a name', (tester) async {
      useLargeView(tester);
      final dataSource = spacesSource();
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      await chooseSpace(tester, 'space-manage');
      await tester.enterText(find.byKey(const Key('space-name')), '  ');
      await tester.tap(find.byKey(const Key('spaces-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('spaces-name-error')), findsOneWidget);
      expect(dataSource.spaceSaves, isEmpty);
    });

    testWidgets('deleting the active space shows everything again', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = spacesSource(activeSpaceId: 'space.work');
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('folder-home.inbox')), findsNothing);

      await chooseSpace(tester, 'space-manage');
      await tester.tap(find.byKey(const Key('space-delete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('space-entry-space.work')), findsNothing);
      await tester.tap(find.byKey(const Key('spaces-save')));
      await tester.pumpAndSettle();

      expect(dataSource.spaceSaves, [<WorkspaceSpace>[]]);
      expect(dataSource.activeSpaceSaves, [null]);
      expect(find.byKey(const Key('folder-home.inbox')), findsOneWidget);
    });
  });

  group('microsoft collections', () {
    MailAccountConfig microsoftAccount({bool calendarAccessMissing = false}) =>
        MailAccountConfig(
          id: 'account.exchange',
          provider: 'microsoft_graph',
          displayName: 'Exchange',
          email: 'timm@example.org',
          imapHost: '',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'timm@example.org',
          smtpHost: '',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'timm@example.org',
          authentication: 'oauth2',
          oauthProvider: 'microsoft_graph',
          calendarAccessMissing: calendarAccessMissing,
        );

    void useLargeView(WidgetTester tester) {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('offers a new sign-in to bring the calendars along', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = RecordingMailDataSource(
        configuredAccounts: [microsoftAccount(calendarAccessMissing: true)],
        configuredMessages: const [],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('module-Kalender')));
      await tester.pumpAndSettle();

      final prompt = find.byKey(const Key('calendar-access-account.exchange'));
      expect(prompt, findsOneWidget);
      expect(
        find.textContaining('Exchange: Kalender, Kontakte und Aufgaben'),
        findsOneWidget,
      );
      // No server address to type: the DAV setup is not offered instead.
      expect(find.byKey(const Key('calendar-add-account')), findsNothing);

      await tester.tap(prompt);
      await tester.pumpAndSettle();
      expect(find.byType(AccountSetupDialog), findsOneWidget);
    });

    testWidgets('synchronizes the calendars of a Microsoft account', (
      tester,
    ) async {
      useLargeView(tester);
      final dataSource = RecordingMailDataSource(
        configuredAccounts: [microsoftAccount()],
        configuredMessages: const [],
        configuredCollections: const [
          WorkspaceCollection(
            id: 'account.exchange.cal',
            accountId: 'account.exchange',
            kind: CollectionKind.calendar,
            name: 'Kalender',
            color: '#0F6CBD',
          ),
          WorkspaceCollection(
            id: 'account.exchange.todo',
            accountId: 'account.exchange',
            kind: CollectionKind.taskList,
            name: 'Aufgaben',
          ),
        ],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('title-sync')));
      await tester.pumpAndSettle();
      expect(
        dataSource.davSyncCalls,
        1,
        reason: 'no DAV account, but the Microsoft account brings calendars',
      );

      await tester.tap(find.byKey(const Key('module-Kalender')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('collection-toggle-account.exchange.cal')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('calendar-add-account')), findsNothing);
      expect(
        find.byKey(const Key('calendar-access-account.exchange')),
        findsNothing,
      );

      // Microsoft calendars hold appointments only; tasks go to To Do.
      await tester.tap(find.byKey(const Key('module-Aufgaben')));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('collection-toggle-account.exchange.todo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('collection-toggle-account.exchange.cal')),
        findsNothing,
      );
    });
  });

  testWidgets('shows pending IMAP operations in the status bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaicentaApp(
        mailDataSource: RecordingMailDataSource(pendingOperations: 2),
      ),
    );

    expect(find.textContaining('2 ausstehend'), findsOneWidget);
  });

  testWidgets('switches to dark mode and persists the profile preference', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    expect(
      Theme.of(
        tester.element(find.byKey(const Key('classic-folder-pane'))),
      ).brightness,
      Brightness.light,
    );

    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Optionen')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('dark-mode-toggle')));
    await tester.pumpAndSettle();

    expect(dataSource.darkModeSaves, [true]);
    expect(
      Theme.of(
        tester.element(find.byKey(const Key('classic-folder-pane'))),
      ).brightness,
      Brightness.dark,
    );
  });

  testWidgets('switches the whole app to English from the options', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => setAppLocale(const Locale('de')));
    final saved = <AppLanguage>[];

    await tester.pumpWidget(
      MaicentaApp(
        mailDataSource: RecordingMailDataSource(),
        locale: null,
        language: AppLanguage.german,
        onLanguageSaved: (language) async => saved.add(language),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Datei'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Optionen')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('options-language')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('English').last);
    await tester.pumpAndSettle();

    expect(saved, [AppLanguage.english]);
    expect(appL10n.localeName, 'en');
    // The open dialog and the workspace behind it follow at once.
    expect(find.text('Language'), findsOneWidget);
    expect(find.text('File'), findsOneWidget);
    expect(find.text('Datei'), findsNothing);
  });

  testWidgets('the view ribbon switches between light and dark mode', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Ansicht')));
    await tester.pump();
    expect(find.text('Dunkler Modus'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ribbon-action-Dunkler Modus')));
    await tester.pumpAndSettle();

    expect(dataSource.darkModeSaves, [true]);
    expect(find.text('Heller Modus'), findsOneWidget);
  });

  testWidgets('moves a message to a mailbox by drag and drop', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    final message = find.byType(MessageTile).first;
    final archive = find.byKey(
      const Key('message-drop-personal.archive-folder'),
    );
    final start = tester.getCenter(message);
    final destination = tester.getCenter(archive);
    await tester.dragFrom(start, destination - start);
    await tester.pumpAndSettle();

    expect(dataSource.updatedMessages, hasLength(1));
    expect(dataSource.updatedMessages.single.mailboxId, 'personal.archive');
  });

  testWidgets('right click opens Outlook-style mail actions', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tapAt(
      tester.getCenter(find.byType(MessageTile).first),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    for (final action in const [
      'open',
      'reply',
      'replyAll',
      'forward',
      'toggleRead',
      'toggleFlag',
      'archive',
      'move',
      'spam',
      'delete',
    ]) {
      expect(find.byKey(Key('mail-context-$action')), findsOneWidget);
    }
  });

  testWidgets('trash button on a mail row moves it to the trash', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    final tile = tester.widget<MessageTile>(find.byType(MessageTile).first);
    await tester.tap(find.byKey(Key('message-trash-${tile.message.id}')));
    await tester.pumpAndSettle();

    expect(dataSource.updatedMessages, hasLength(1));
    expect(dataSource.updatedMessages.single.id, tile.message.id);
    expect(dataSource.updatedMessages.single.mailboxId, 'personal.trash');
  });

  testWidgets('deleting the selected mail selects the next one below', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    List<MessageTile> tiles() =>
        tester.widgetList<MessageTile>(find.byType(MessageTile)).toList();
    final ids = tiles().map((tile) => tile.message.id).toList();
    expect(ids.length, greaterThanOrEqualTo(3));

    await tester.tap(find.byType(MessageTile).at(1));
    await tester.pumpAndSettle();
    expect(tiles().singleWhere((tile) => tile.selected).message.id, ids[1]);

    await tester.tap(find.byKey(Key('message-trash-${ids[1]}')));
    await tester.pumpAndSettle();
    expect(tiles().singleWhere((tile) => tile.selected).message.id, ids[2]);

    // Deleting a mail above the selection keeps the selected mail.
    await tester.tap(find.byKey(Key('message-trash-${ids[0]}')));
    await tester.pumpAndSettle();
    expect(tiles().singleWhere((tile) => tile.selected).message.id, ids[2]);
  });

  testWidgets('a deleted mail slides out of the list', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    final id = tester
        .widget<MessageTile>(find.byType(MessageTile).first)
        .message
        .id;
    await tester.tap(find.byKey(Key('message-trash-$id')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));

    // The row is still there for a moment while it slides out ...
    expect(find.byKey(ValueKey('leaving-$id')), findsOneWidget);

    await tester.pumpAndSettle();
    // ... and gone afterwards.
    expect(find.byKey(ValueKey('leaving-$id')), findsNothing);
    expect(
      tester
          .widgetList<MessageTile>(find.byType(MessageTile))
          .where((tile) => tile.message.id == id),
      isEmpty,
    );
    expect(find.byKey(const Key('notice-icon-success')), findsOneWidget);
  });

  testWidgets('the search field is as tall as the scope button beside it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.pumpAndSettle();

    final frame = find.byKey(const Key('global-search-frame'));
    final scope = tester.getRect(find.byKey(const Key('search-scope')));
    expect(tester.getRect(frame).top, scope.top);
    expect(tester.getRect(frame).height, scope.height);
    expect(tester.getRect(frame).left, scope.right);

    Color borderColor() =>
        ((tester.widget<AnimatedContainer>(frame).decoration! as BoxDecoration)
                    .border!
                as Border)
            .top
            .color;
    expect(borderColor(), isNot(MaicentaApp.primaryBlue));
    await tester.tap(find.byKey(const Key('global-search')));
    await tester.pump();
    expect(borderColor(), MaicentaApp.primaryBlue);
  });

  testWidgets('keyboard shortcuts act on the selected mail', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(MessageTile).first);
    await tester.pumpAndSettle();

    // Delete inside the search field edits the text and keeps the mail.
    await tester.tap(find.byKey(const Key('global-search')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    // Selecting the unread mail only marked it as read.
    Iterable<DemoMessage> trashed() => dataSource.updatedMessages.where(
      (message) => message.mailboxId == 'personal.trash',
    );
    expect(trashed(), isEmpty);

    // Selecting a mail takes the focus back; Delete trashes it. (A second
    // click on the same row would count as a double click.)
    final second = tester
        .widget<MessageTile>(find.byType(MessageTile).at(1))
        .message;
    await tester.tap(find.byType(MessageTile).at(1));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(trashed().single.id, second.id);

    // Ctrl+R answers the mail that is selected now.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyR);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    final subject = tester.widget<TextField>(
      find.byKey(const Key('compose-subject')),
    );
    expect(subject.controller?.text, startsWith('Re: '));
    await tester.tap(find.byKey(const Key('floating-window-close')).last);
    await tester.pumpAndSettle();
  });

  testWidgets('Delete leaves mail alone after a click into the reading pane '
      'and a move can be undone', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    final first = tester
        .widget<MessageTile>(find.byType(MessageTile).first)
        .message;
    await tester.tap(find.byType(MessageTile).first);
    await tester.pumpAndSettle();
    Iterable<DemoMessage> trashed() => dataSource.updatedMessages.where(
      (message) => message.mailboxId == 'personal.trash',
    );

    // Keys pressed after a click into the mail text belong to the text.
    await tester.tapAt(
      tester.getBottomRight(find.byKey(const Key('reading-pane'))) -
          const Offset(20, 20),
    );
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pumpAndSettle();
    expect(trashed(), isEmpty);

    // Back in the list, Delete trashes the mail, and Undo brings it back.
    final second = tester
        .widget<MessageTile>(find.byType(MessageTile).at(1))
        .message;
    await tester.tap(find.byType(MessageTile).at(1));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.delete);
    await tester.pumpAndSettle();
    expect(trashed().single.id, second.id);
    expect(first.id, isNot(second.id));

    await tester.tap(find.byKey(const ValueKey('notice-undo')));
    await tester.pumpAndSettle();
    expect(dataSource.updatedMessages.last.id, second.id);
    expect(dataSource.updatedMessages.last.mailboxId, second.mailboxId);
    expect(
      find.byWidgetPredicate(
        (widget) => widget is MessageTile && widget.message.id == second.id,
      ),
      findsOneWidget,
    );
  });

  group('a server draft that is not complete here', () {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'work@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'work@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'work@example.org',
    );
    const serverDraft = DemoMessage(
      id: 'mail.server-draft',
      accountId: 'account.work',
      mailboxId: 'work.drafts',
      sender: 'Entwurf',
      email: 'work@example.org',
      subject: 'Angebot für Anna',
      preview: 'Hier ist das Angebot',
      body: '<p>Hier ist das Angebot</p>',
      plainText: 'Hier ist das Angebot',
      time: '09:00',
      hasAttachment: true,
      attachments: [
        MailAttachmentData(
          id: 'attachment.offer',
          fileName: 'Angebot.pdf',
          contentType: 'application/pdf',
          sizeBytes: 2048,
          availableLocally: false,
        ),
      ],
      draft: true,
      draftTo: 'anna@example.org',
    );
    const preparedDraft = DemoMessage(
      id: 'mail.server-draft',
      accountId: 'account.work',
      mailboxId: 'work.drafts',
      sender: 'Entwurf',
      email: 'work@example.org',
      subject: 'Angebot für Anna',
      preview: 'Hier ist das Angebot',
      body: '<p>Hier ist das <b>Angebot</b></p>',
      plainText: 'Hier ist das Angebot',
      time: '09:00',
      hasAttachment: true,
      attachments: [
        MailAttachmentData(
          id: 'attachment.offer',
          fileName: 'Angebot.pdf',
          contentType: 'application/pdf',
          sizeBytes: 2048,
          availableLocally: true,
        ),
      ],
      draft: true,
      editableDraft: true,
      draftTo: 'anna@example.org',
    );

    Future<RecordingMailDataSource> openDraft(
      WidgetTester tester, {
      Object? error,
    }) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dataSource =
          RecordingMailDataSource(
              configuredAccounts: const [account],
              configuredFolders: const [
                MailFolder(
                  id: 'work.inbox',
                  accountId: 'account.work',
                  displayName: 'INBOX',
                  role: 'inbox',
                  unreadCount: 0,
                  totalCount: 0,
                ),
                MailFolder(
                  id: 'work.drafts',
                  accountId: 'account.work',
                  displayName: 'Drafts',
                  role: 'drafts',
                  unreadCount: 0,
                  totalCount: 1,
                ),
              ],
              configuredMessages: const [serverDraft],
            )
            ..preparedDraft = preparedDraft
            ..prepareDraftError = error;
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('folder-work.drafts')));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(MessageTile).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('reading-edit-draft')));
      await tester.pumpAndSettle();
      return dataSource;
    }

    testWidgets('is downloaded and opens with its attachment', (tester) async {
      final dataSource = await openDraft(tester);

      expect(dataSource.prepareDraftCalls, 1);
      final subject = tester.widget<TextField>(
        find.byKey(const Key('compose-subject')),
      );
      expect(subject.controller?.text, 'Angebot für Anna');
      final editor = tester.widget<QuillEditor>(
        find.byKey(const Key('compose-editor')),
      );
      expect(editor.controller.document.toDelta().toJson(), [
        {'insert': 'Hier ist das '},
        {
          'insert': 'Angebot',
          'attributes': {'bold': true},
        },
        {'insert': '\n'},
      ]);
      expect(
        find.descendant(
          of: find.byKey(const Key('compose-attachment-0')),
          matching: find.textContaining('Angebot.pdf'),
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('floating-window-close')).last);
      await tester.pumpAndSettle();
    });

    testWidgets('stays read-only and says why when the download fails', (
      tester,
    ) async {
      final dataSource = await openDraft(
        tester,
        error: 'Der Text des Entwurfs konnte nicht vollständig geladen werden.',
      );

      expect(dataSource.prepareDraftCalls, 1);
      expect(find.byKey(const Key('compose-subject')), findsNothing);
      expect(find.text('Entwurf kann nicht bearbeitet werden'), findsOneWidget);
      expect(find.textContaining('nicht vollständig geladen'), findsOneWidget);
    });
  });

  testWidgets('ribbon tooltips name the keyboard shortcut', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.pumpAndSettle();

    Finder tooltip(String message) => find.byWidgetPredicate(
      (widget) => widget is Tooltip && widget.message == message,
    );
    expect(tooltip('Antworten (Strg+R)'), findsOneWidget);
    expect(tooltip('Allen antworten (Strg+Umschalt+R)'), findsOneWidget);
    expect(tooltip('Löschen (Entf)'), findsOneWidget);
  });

  testWidgets('the trash button of a mail in the trash deletes it for good', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const trashedMessage = DemoMessage(
      id: 'message.trashed',
      mailboxId: 'personal.trash',
      sender: 'Absender',
      email: 'sender@example.org',
      subject: 'Bereits gelöscht',
      preview: 'Nachricht',
      body: '<p>Nachricht</p>',
      time: 'Jetzt',
    );
    final dataSource = RecordingMailDataSource(
      configuredMessages: const [trashedMessage],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('folder-personal.trash')));
    await tester.pumpAndSettle();

    expect(find.byType(MessageTile), findsOneWidget);
    final button = find.byKey(const Key('message-trash-message.trashed'));
    expect(
      tester.widget<TrashButton>(button).tooltip,
      'Endgültig löschen',
      reason: 'it no longer moves the mail anywhere',
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete-for-good')));
    await tester.pumpAndSettle();

    expect(dataSource.permanentlyDeleted, ['message.trashed']);
    expect(dataSource.updatedMessages, isEmpty);
    expect(find.byType(MessageTile), findsNothing);
  });

  testWidgets('context menu moves a mail into the junk folder', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tapAt(
      tester.getCenter(find.byType(MessageTile).first),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mail-context-spam')));
    await tester.pumpAndSettle();

    expect(dataSource.updatedMessages, hasLength(1));
    expect(dataSource.updatedMessages.single.mailboxId, 'personal.junk');
  });

  testWidgets('context move submenu moves a mail to a selected folder', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tapAt(
      tester.getCenter(find.byType(MessageTile).first),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('mail-context-move')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('mail-context-move-personal.archive')),
    );
    await tester.pumpAndSettle();

    expect(dataSource.updatedMessages, hasLength(1));
    expect(dataSource.updatedMessages.single.mailboxId, 'personal.archive');
  });

  testWidgets('junk context menu offers not spam and restores the inbox', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const junkMessage = DemoMessage(
      id: 'message.junk',
      mailboxId: 'personal.junk',
      sender: 'Newsletter',
      email: 'news@example.org',
      subject: 'Kein Spam',
      preview: 'Nachricht',
      body: '<p>Nachricht</p>',
      time: 'Jetzt',
    );
    final dataSource = RecordingMailDataSource(
      configuredMessages: const [junkMessage],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('folder-personal.junk')));
    await tester.pumpAndSettle();
    await tester.tapAt(
      tester.getCenter(find.byType(MessageTile).first),
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('mail-context-notSpam')), findsOneWidget);
    expect(find.byKey(const Key('mail-context-spam')), findsNothing);
    await tester.tap(find.byKey(const Key('mail-context-notSpam')));
    await tester.pumpAndSettle();
    expect(dataSource.updatedMessages.single.mailboxId, 'personal.inbox');
  });

  testWidgets('adds, reorders and removes favorite folders by drag and drop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    Future<void> dragBetween(Finder source, Finder target) async {
      final start = tester.getCenter(source);
      final destination = tester.getCenter(target);
      await tester.dragFrom(start, destination - start);
      await tester.pumpAndSettle();
    }

    await dragBetween(
      find.byKey(const Key('folder-personal.archive')),
      find.byKey(const Key('favorite-drop-zone')),
    );
    expect(dataSource.favoriteFolderSaves.last.last, 'personal.archive');
    expect(
      find.byKey(const Key('favorite-folder-personal.archive')),
      findsOneWidget,
    );

    await dragBetween(
      find.byKey(const Key('favorite-folder-personal.archive')),
      find.byKey(const Key('favorite-drop-before-personal.inbox')),
    );
    expect(dataSource.favoriteFolderSaves.last.first, 'personal.archive');

    await dragBetween(
      find.byKey(const Key('favorite-folder-personal.archive')),
      find.byKey(const Key('favorite-remove-account-personal')),
    );
    expect(
      dataSource.favoriteFolderSaves.last,
      isNot(contains('personal.archive')),
    );
    expect(
      find.byKey(const Key('favorite-folder-personal.archive')),
      findsNothing,
    );
  });

  testWidgets('adds and removes favorite folders from the folder menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    const add = Key('folder-context-addFavorite');
    const remove = Key('folder-context-removeFavorite');
    const inTree = Key('folder-personal.archive');
    const inFavorites = Key('favorite-folder-personal.archive');
    Future<void> openMenu(Key folder) async {
      await tester.tap(find.byKey(folder), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
    }

    await openMenu(inTree);
    expect(find.byKey(remove), findsNothing);
    await tester.tap(find.byKey(add));
    await tester.pumpAndSettle();
    expect(dataSource.favoriteFolderSaves.last.last, 'personal.archive');
    expect(find.byKey(inFavorites), findsOneWidget);

    // The entry in the favorites list offers the removal.
    await openMenu(inFavorites);
    expect(find.byKey(add), findsNothing);
    await tester.tap(find.byKey(remove));
    await tester.pumpAndSettle();
    expect(
      dataSource.favoriteFolderSaves.last,
      isNot(contains('personal.archive')),
    );
    expect(find.byKey(inFavorites), findsNothing);

    // So does the folder itself in the account's tree.
    await openMenu(inTree);
    await tester.tap(find.byKey(add));
    await tester.pumpAndSettle();
    await openMenu(inTree);
    await tester.tap(find.byKey(remove));
    await tester.pumpAndSettle();
    expect(find.byKey(inFavorites), findsNothing);
    expect(find.byKey(inTree), findsOneWidget);
  });

  testWidgets('rearranges sibling folders of an account by drag and drop', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    double rowTop(String folderId) =>
        tester.getTopLeft(find.byKey(Key('folder-$folderId'))).dy;
    expect(rowTop('personal.drafts'), lessThan(rowTop('personal.archive')));

    // Dragging upwards lands above the target folder.
    final archive = tester.getCenter(
      find.byKey(const Key('folder-personal.archive')),
    );
    final drafts = tester.getCenter(
      find.byKey(const Key('folder-personal.drafts')),
    );
    await tester.dragFrom(archive, drafts - archive);
    await tester.pumpAndSettle();

    expect(dataSource.folderOrderSaves.single, [
      'personal.inbox',
      'personal.archive',
      'personal.drafts',
      'personal.sent',
      'personal.trash',
      'personal.junk',
    ]);
    expect(rowTop('personal.archive'), lessThan(rowTop('personal.drafts')));

    // Dragging downwards lands below the target folder.
    final inbox = tester.getCenter(
      find.byKey(const Key('folder-personal.inbox')),
    );
    final sent = tester.getCenter(
      find.byKey(const Key('folder-personal.sent')),
    );
    await tester.dragFrom(inbox, sent - inbox);
    await tester.pumpAndSettle();
    expect(dataSource.folderOrderSaves.last, [
      'personal.archive',
      'personal.drafts',
      'personal.sent',
      'personal.inbox',
      'personal.trash',
      'personal.junk',
    ]);

    // A favorite dropped onto the account tree does not rearrange it.
    final favorite = tester.getCenter(
      find.byKey(const Key('favorite-folder-personal.drafts')),
    );
    final junk = tester.getCenter(
      find.byKey(const Key('folder-personal.junk')),
    );
    await tester.dragFrom(favorite, junk - favorite);
    await tester.pumpAndSettle();
    expect(dataSource.folderOrderSaves, hasLength(2));
  });

  testWidgets('opens a detailed classic message window on double click', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    await tester.tap(find.byType(MessageTile).first);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byType(MessageTile).first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('floating-window-title')), findsOneWidget);
    expect(find.byKey(const Key('classic-message-tabs')), findsOneWidget);
    expect(find.byKey(const Key('classic-message-ribbon')), findsOneWidget);
    expect(find.byKey(const Key('classic-message-header')), findsOneWidget);
    expect(find.byKey(const Key('message-window-html-body')), findsOneWidget);
    // Selecting text scrolls the window along: the selection spans its
    // scroll view instead of sitting inside it.
    expect(
      find.ancestor(
        of: find
            .ancestor(
              of: find.byKey(const Key('message-window-html-body')),
              matching: find.byType(SingleChildScrollView),
            )
            .first,
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('message-window-reply')), findsOneWidget);
    expect(find.byKey(const Key('message-window-reply-all')), findsOneWidget);
    expect(find.byKey(const Key('message-window-forward')), findsOneWidget);

    await tester.tap(find.byKey(const Key('message-tab-Ansicht')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('message-zoom-in')));
    await tester.pump();
    expect(find.text('110 %'), findsOneWidget);

    await tester.tap(find.byKey(const Key('message-tab-Nachricht')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('message-window-toggle-flag')));
    await tester.pumpAndSettle();
    expect(dataSource.updatedMessages.last.flagged, isTrue);

    await tester.tap(find.byKey(const Key('floating-window-close')).last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('classic-message-tabs')), findsNothing);
  });

  testWidgets('loads older locally catalogued messages page by page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const newest = DemoMessage(
      id: 'message.newest',
      mailboxId: 'paged.inbox',
      sender: 'Neu',
      email: 'new@example.org',
      subject: 'Neueste Nachricht',
      preview: '',
      body: '<p>Neu</p>',
      time: 'Heute',
    );
    const older = DemoMessage(
      id: 'message.older',
      mailboxId: 'paged.inbox',
      sender: 'Alt',
      email: 'old@example.org',
      subject: 'Ältere Nachricht',
      preview: '',
      body: '<p>Alt</p>',
      time: 'Gestern',
    );
    final dataSource = RecordingMailDataSource(
      configuredFolders: const [
        MailFolder(
          id: 'paged.inbox',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 2,
        ),
      ],
      configuredMessages: const [newest],
      configuredMailboxPage: const [older],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    expect(find.text('1 von 2 Elementen'), findsOneWidget);

    await tester.tap(find.byKey(const Key('load-more-messages')));
    await tester.pumpAndSettle();

    expect(dataSource.loadMailboxPageCalls, 1);
    expect(find.text('Ältere Nachricht'), findsWidgets);
    expect(find.text('2 Elemente'), findsOneWidget);
  });

  testWidgets('lists older unread mail without breaking the folder pages', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    DemoMessage mail(String id, int receivedAtMs, {bool unread = false}) =>
        DemoMessage(
          id: id,
          mailboxId: 'paged.inbox',
          sender: 'Absender',
          email: 'sender@example.org',
          subject: 'Betreff $id',
          preview: '',
          body: '<p>$id</p>',
          time: 'Heute',
          unread: unread,
          receivedAtMs: receivedAtMs,
        );
    // The snapshot holds the newest mail of the folder and, ahead of its
    // pages, an old unread one.
    final oldUnread = mail('old-unread', 1000, unread: true);
    final dataSource = RecordingMailDataSource(
      configuredFolders: const [
        MailFolder(
          id: 'paged.inbox',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 1,
          totalCount: 3,
        ),
      ],
      configuredMessages: [
        mail('newest', 3000),
        oldUnread.copyWith(loadedOutOfOrder: true),
      ],
      configuredMailboxPage: [mail('middle', 2000), oldUnread],
    );
    Iterable<String> listedIds() => tester
        .widgetList<MessageTile>(find.byType(MessageTile))
        .map((tile) => tile.message.id);

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    expect(listedIds(), ['newest'], reason: 'it would follow after a gap');

    await tester.tap(find.byKey(const Key('folder-virtual.unread')));
    await tester.pumpAndSettle();
    expect(listedIds(), ['old-unread']);

    await tester.tap(find.byKey(const Key('folder-paged.inbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('load-more-messages')));
    await tester.pumpAndSettle();
    expect(dataSource.loadMailboxOffsets, [1]);
    expect(listedIds(), ['newest', 'middle', 'old-unread']);
    expect(find.byKey(const Key('load-more-messages')), findsNothing);
  });

  testWidgets('continues bounded catalogue passes until history is complete', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      syncCatalogRemaining: const [500, 250, 0],
      syncDeltaMailboxes: 3,
      syncFullMailboxes: 1,
      syncQresyncMailboxes: 2,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();

    expect(dataSource.synchronizeCalls, 3);
    await tester.tap(
      find.byKey(const Key('ribbon-action-Fortschritt anzeigen')),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('3 Ordner per Delta, 1 als Vollabgleich'),
      findsOneWidget,
    );
    expect(find.textContaining('2 Ordner nutzten QRESYNC'), findsOneWidget);
  });

  testWidgets('offers a new sign-in when account access was revoked', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
          authentication: 'oauth2',
          oauthProvider: 'google',
        ),
      ],
      syncWarnings: const [
        'Arbeit: maicenta:reauthentication-required:account.work:'
            'mail server authentication failed: [AUTHENTICATIONFAILED]',
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();

    expect(find.text('Erneute Anmeldung nötig'), findsOneWidget);
    expect(
      find.textContaining('Der Zugriff auf „Arbeit“ wurde widerrufen'),
      findsOneWidget,
    );
    expect(find.textContaining('AUTHENTICATIONFAILED'), findsNothing);

    await tester.tap(find.byKey(const Key('reauthentication-sign-in')));
    await tester.pumpAndSettle();
    expect(find.byType(AccountSetupDialog), findsOneWidget);
    expect(find.text('user@example.org'), findsWidgets);
  });

  testWidgets(
    'asks to sign in again only when a background sign-in fails twice',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dataSource = RecordingMailDataSource(
        automaticSynchronization: true,
        configuredAccounts: const [_workAccount],
        syncWarnings: const [
          'Arbeit: maicenta:reauthentication-required:account.work:'
              'mail server authentication failed: Login failed',
        ],
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      // The first rejection in the background may be a passing hiccup.
      expect(dataSource.synchronizeCalls, 1);
      expect(find.text('Erneute Anmeldung nötig'), findsNothing);

      await tester.pump(const Duration(minutes: 5));
      await tester.pumpAndSettle();

      expect(dataSource.synchronizeCalls, 2);
      expect(find.text('Erneute Anmeldung nötig'), findsOneWidget);
      expect(
        find.textContaining('hat das Passwort wiederholt abgelehnt'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('reauthentication-later')));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('waits for the connection instead of blaming the account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final warnings = [
      'Arbeit: the OAuth authorization server could not be reached',
    ];
    final dataSource = RecordingMailDataSource(
      automaticSynchronization: true,
      configuredAccounts: const [_workAccount],
      syncWarnings: warnings,
    );
    var reach = ServerReach.unreachable;
    final probed = <Set<ServerEndpoint>>[];
    await tester.pumpWidget(
      MaicentaApp(
        mailDataSource: dataSource,
        serverProbe: (servers) async {
          probed.add(servers);
          return reach;
        },
      ),
    );
    await tester.pumpAndSettle();

    expect(dataSource.synchronizeCalls, 1);
    expect(probed.single, {const ServerEndpoint('imap.example.org', 993)});
    expect(find.text('Keine Verbindung'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(dataSource.downloadOfflineCalls, 0);

    // Still offline: only the connection is checked.
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(probed, hasLength(2));
    expect(dataSource.synchronizeCalls, 1);

    // Synchronizing by hand explains what to do instead of listing errors.
    reach = ServerReach.intercepted;
    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alle Ordner'));
    await tester.pumpAndSettle();
    expect(dataSource.synchronizeCalls, 2);
    expect(find.textContaining('melde dich dort beim WLAN an'), findsOneWidget);
    expect(find.textContaining('OAuth'), findsNothing);
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();

    // Back online: synchronizes by itself and stops checking.
    reach = ServerReach.reachable;
    warnings.clear();
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(dataSource.synchronizeCalls, 3);
    expect(find.text('Keine Verbindung'), findsNothing);
    final checks = probed.length;
    await tester.pump(const Duration(seconds: 60));
    await tester.pumpAndSettle();
    expect(probed, hasLength(checks));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a rejected sign-in is not taken for a missing connection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      automaticSynchronization: true,
      configuredAccounts: const [_workAccount],
      syncWarnings: const [
        'Arbeit: maicenta:reauthentication-required:account.work:'
            'mail server authentication failed: Login failed',
      ],
    );
    await tester.pumpWidget(
      MaicentaApp(
        mailDataSource: dataSource,
        serverProbe: (_) async => ServerReach.unreachable,
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(find.text('Erneute Anmeldung nötig'), findsOneWidget);
    await tester.tap(find.byKey(const Key('reauthentication-later')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('continues right after a pass that left folders out', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [_workAccount],
      // The quick first pass reaches only the inbox; its small catalogue
      // count must not make the larger full pass look stalled.
      syncCatalogRemaining: const [10, 400, 150, 0],
      syncMailboxesRemaining: const [8],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();

    expect(dataSource.synchronizeCalls, 4);
    expect(find.textContaining('keinen weiteren Fortschritt'), findsNothing);
  });

  testWidgets('says that mail is loading while a new account syncs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gate = Completer<void>();
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [_workAccount],
      configuredMessages: const [],
      synchronizeGate: gate,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pump();

    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('message-list-first-sync')), findsOneWidget);
    expect(find.text('Keine Nachrichten gefunden'), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('turns the sync icons while a sync is running', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final gate = Completer<void>();
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [_workAccount],
      synchronizeGate: gate,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    expect(find.byKey(const Key('sync-icon-spinning')), findsNothing);

    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pump();
    await tester.pump();

    // The title bar button and both Send/Receive ribbon buttons turn.
    expect(find.byKey(const Key('sync-icon-spinning')), findsNWidgets(3));
    // The title bar and "Alle Ordner" say why in their tooltips.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Tooltip &&
            widget.message == 'Der Abgleich mit den Konten läuft.',
      ),
      findsNWidgets(2),
    );

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('sync-icon-spinning')), findsNothing);
  });

  testWidgets('switches to calendar module', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('module-Kalender')));
    await tester.pumpAndSettle();

    // The week view opens on the current week and shows today's demo event.
    expect(find.byKey(const Key('calendar-range-label')), findsOneWidget);
    expect(find.text('Team-Stand-up'), findsOneWidget);
    expect(find.text('Persönlicher Kalender'), findsOneWidget);

    await tester.tap(find.byKey(const Key('calendar-view-month')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Team-Stand-up'), findsOneWidget);
    expect(
      find.text(formatMonthYear(DateTime.now())),
      findsWidgets,
      reason: 'the month heading and the mini calendar name the month',
    );

    await tester.tap(find.byKey(const Key('calendar-view-day')));
    await tester.pumpAndSettle();
    expect(find.text(formatLongDate(DateTime.now())), findsWidgets);

    // Switching the personal calendar off hides its events.
    await tester.tap(find.byKey(const Key('calendar-personal-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Team-Stand-up'), findsNothing);
  });

  testWidgets('creates and edits an appointment through the event window', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource(configuredCalendarEvents: []);
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Kalender')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    final today = formatDate(DateTime.now());
    await tester.enterText(
      find.byKey(const Key('event-title')),
      'Kundentermin',
    );
    await tester.enterText(find.byKey(const Key('event-location')), 'Hamburg');
    await tester.enterText(find.byKey(const Key('event-start-date')), today);
    await tester.enterText(find.byKey(const Key('event-start-time')), '13:00');
    await tester.enterText(find.byKey(const Key('event-end-date')), today);
    await tester.enterText(find.byKey(const Key('event-end-time')), '12:00');
    await tester.enterText(
      find.byKey(const Key('event-description')),
      'Vertrag besprechen',
    );
    await tester.tap(find.byKey(const Key('event-save')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('event-range-error')),
      findsOneWidget,
      reason: 'an end before the start is rejected',
    );
    expect(dataSource.savedEvents, isEmpty);

    await tester.enterText(find.byKey(const Key('event-end-time')), '14:30');
    await tester.tap(find.byKey(const Key('event-save')));
    await tester.pumpAndSettle();

    expect(dataSource.savedEvents, hasLength(1));
    final saved = dataSource.savedEvents.single;
    expect(saved.title, 'Kundentermin');
    expect(saved.location, 'Hamburg');
    expect(saved.description, 'Vertrag besprechen');
    expect(saved.startsAt.hour, 13);
    expect(saved.endsAt.hour, 14);
    expect(saved.endsAt.minute, 30);
    expect(saved.reminderMinutesBefore, 15);
    expect(find.text('Kundentermin'), findsOneWidget);

    // Opening the event again shows the editor with delete available.
    await tester.tap(find.byKey(Key('calendar-event-${saved.id}')));
    await tester.pumpAndSettle();
    expect(_windowTitle(tester), saved.title);
    await tester.tap(find.byKey(const Key('event-all-day')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('event-save')));
    await tester.pumpAndSettle();
    expect(dataSource.savedEvents.last.allDay, isTrue);
    expect(find.text('Kundentermin'), findsOneWidget);

    await tester.tap(find.byKey(Key('calendar-chip-${saved.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-delete-confirm')));
    await tester.pumpAndSettle();
    expect(dataSource.deletedEventIds, [saved.id]);
    expect(find.text('Kundentermin'), findsNothing);
  });

  testWidgets('short appointments fit their block in the day view', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final now = DateTime.now();
    DateTime at(int hour, int minute) =>
        DateTime(now.year, now.month, now.day, hour, minute);
    final dataSource = RecordingMailDataSource(
      configuredCalendarEvents: [
        for (final (index, minutes) in [5, 15, 25, 40].indexed)
          LocalCalendarItem(
            id: 'local.event.short$minutes',
            title: 'Besichtigung mit Herrn Lewandowski',
            location: 'Hamburg',
            startsAt: at(9 + 2 * index, 0),
            endsAt: at(9 + 2 * index, minutes),
          ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Kalender')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('calendar-view-day')));
    // Real fonts, enlarged system text, or emoji in a title need more room
    // than the test font, so the text is enlarged here.
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    for (final minutes in [5, 15, 25, 40]) {
      expect(
        find.descendant(
          of: find.byKey(Key('calendar-event-local.event.short$minutes')),
          matching: find.textContaining('Lewandowski'),
        ),
        findsOneWidget,
        reason: 'a $minutes-minute appointment still shows its title',
      );
    }

    for (final view in ['week', 'month']) {
      await tester.tap(find.byKey(Key('calendar-view-$view')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'the $view view fits');
    }
  });

  testWidgets('filters messages using global search', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.enterText(find.byKey(const Key('global-search')), 'Anna');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();

    expect(find.text('Anna Schneider'), findsWidgets);
    expect(find.text('Open Source Weekly'), findsNothing);
  });

  testWidgets('clears the search when a folder is picked', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.enterText(find.byKey(const Key('global-search')), 'Telekom');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('Keine Nachrichten gefunden'), findsOneWidget);

    await tester.tap(find.byKey(const Key('folder-personal.inbox')));
    await tester.pump();

    final search = tester.widget<TextField>(
      find.byKey(const Key('global-search')),
    );
    expect(search.controller?.text, isEmpty);
    expect(find.text('Keine Nachrichten gefunden'), findsNothing);
    expect(find.text('Willkommen bei MAICENTA'), findsWidgets);

    // Also a search still being typed ends there.
    await tester.enterText(find.byKey(const Key('global-search')), 'Tele');
    await tester.tap(find.byKey(const Key('folder-personal.sent')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(dataSource.searchCalls, 1);
    expect(search.controller?.text, isEmpty);
  });

  testWidgets('searches once typing pauses', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    for (final typed in ['T', 'Te', 'Tel', 'Tele', 'Telekom']) {
      await tester.enterText(find.byKey(const Key('global-search')), typed);
      await tester.pump(const Duration(milliseconds: 150));
    }
    expect(dataSource.searchCalls, 0, reason: 'no search while typing');
    expect(
      find.text('Keine Nachrichten gefunden'),
      findsNothing,
      reason: 'the list stays as it was',
    );

    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(dataSource.searchCalls, 1);
    expect(dataSource.lastSearchQuery, 'Telekom');
    expect(find.text('Keine Nachrichten gefunden'), findsOneWidget);

    // Enter searches at once.
    await tester.enterText(find.byKey(const Key('global-search')), 'Glasfaser');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(dataSource.searchCalls, 2);
    expect(dataSource.lastSearchQuery, 'Glasfaser');
    await tester.pump(const Duration(milliseconds: 400));
    expect(dataSource.searchCalls, 2, reason: 'Enter replaced the wait');
  });

  testWidgets('shows asynchronous encrypted-profile search results', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const indexedMessage = DemoMessage(
      id: 'message.indexed',
      mailboxId: 'personal.archive',
      sender: 'Archiv',
      email: 'archive@example.org',
      subject: 'Treffer aus dem verschlüsselten Index',
      preview: 'Nur im vollständigen Profil vorhanden',
      body: '<p>Quantennotiz</p>',
      plainText: 'Quantennotiz',
      time: 'Gestern',
    );
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [indexedMessage],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.enterText(
      find.byKey(const Key('global-search')),
      'Quantennotiz',
    );
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(dataSource.searchCalls, 1);
    expect(
      dataSource.lastSearchIncludedContent,
      isTrue,
      reason: 'like Outlook, the text of messages is searched too',
    );
    expect(find.text('Treffer aus dem verschlüsselten Index'), findsWidgets);
    expect(
      find.byKey(const Key('include-message-content-search')),
      findsNothing,
    );
  });

  testWidgets('finds older mail whose text is only on the server', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const olderMail = DemoMessage(
      id: 'message.telekom',
      mailboxId: 'personal.inbox',
      sender: 'Telekom',
      email: 'glasfaser@telekom.de',
      subject: 'Bestätigung Ihrer Glasfaser-Bestellung',
      preview: 'Mittelstr. 19, 86153 Augsburg',
      body: '<p>Mittelstr. 19, 86153 Augsburg</p>',
      plainText: 'Mittelstr. 19, 86153 Augsburg',
      time: '18.09.2025',
    );
    final gate = Completer<void>();
    final dataSource =
        RecordingMailDataSource(configuredSearchResults: const [])
          ..searchResultsAfterServerSearch = const [olderMail]
          ..serverSearchOutcome = const ServerSearchOutcome(
            downloaded: 1,
            remaining: 3,
          )
          ..serverSearchGate = gate;
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));

    // Typing on: only the finished words go to the servers.
    await tester.enterText(find.byKey(const Key('global-search')), 'telekom');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(
      find.byKey(const Key('global-search')),
      'telekom mittelstr',
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(dataSource.serverSearchQueries, isEmpty);
    await tester.pump(const Duration(milliseconds: 700));
    expect(dataSource.serverSearchQueries, ['telekom mittelstr']);
    expect(find.text('Keine Nachrichten gefunden'), findsOneWidget);
    expect(
      find.byKey(const Key('server-search-running')),
      findsNothing,
      reason: 'a quick server search does not flicker',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('server-search-running')), findsOneWidget);

    gate.complete();
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Bestätigung Ihrer Glasfaser-Bestellung'), findsWidgets);
    expect(find.byKey(const Key('server-search-running')), findsNothing);
    expect(find.text('3 weitere Treffer auf dem Server'), findsOneWidget);

    dataSource.serverSearchOutcome = ServerSearchOutcome.none;
    await tester.tap(find.byKey(const Key('server-search-load-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(dataSource.serverSearchQueries, [
      'telekom mittelstr',
      'telekom mittelstr',
    ]);
    expect(find.byKey(const Key('server-search-more')), findsNothing);

    // Clearing the search ends it.
    await tester.enterText(find.byKey(const Key('global-search')), '');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('server-search-more')), findsNothing);
  });

  testWidgets('searches only where the user chooses', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const inInbox = DemoMessage(
      id: 'message.inbox',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Quanten im Posteingang',
      preview: '',
      body: '<p>Quanten</p>',
      plainText: 'Quanten',
      time: 'Heute',
    );
    const inDrafts = DemoMessage(
      id: 'message.drafts',
      mailboxId: 'personal.drafts',
      sender: 'Ich',
      email: 'me@example.org',
      subject: 'Quanten im Entwurf',
      preview: '',
      body: '<p>Quanten</p>',
      plainText: 'Quanten',
      time: 'Heute',
    );
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [inInbox, inDrafts],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    expect(find.text('Alle Postfächer'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('global-search')), 'Quanten');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(dataSource.lastSearchMailboxIds, isNull);
    expect(find.text('Quanten im Entwurf'), findsWidgets);

    await tester.tap(find.byKey(const Key('search-scope')));
    await tester.pumpAndSettle();
    expect(find.text('Nur der ausgewählte Ordner'), findsOneWidget);
    await tester.tap(find.byKey(const Key('search-scope-currentFolder')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(dataSource.searchCalls, 2, reason: 'the search repeats');
    expect(dataSource.lastSearchMailboxIds, {'personal.inbox'});
    expect(find.text('Aktueller Ordner'), findsOneWidget);
    expect(find.text('Quanten im Posteingang'), findsWidgets);
    expect(find.text('Quanten im Entwurf'), findsNothing);
  });

  testWidgets('orders search results by relevance or newest first', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [
        DemoMessage(
          id: 'message.portal',
          mailboxId: 'personal.archive',
          sender: 'Bayernportal',
          email: 'noreply@bayernportal.de',
          subject: 'Ihr Bescheid',
          preview: '',
          body: '<p>Hallo</p>',
          plainText: 'Hallo',
          time: 'Gestern',
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    Future<void> openSortMenu() async {
      await tester.tap(find.byKey(const Key('mail-sort')));
      await tester.pumpAndSettle();
    }

    await openSortMenu();
    expect(
      find.byKey(const Key('mail-sort-relevance')),
      findsNothing,
      reason: 'a folder has no relevance',
    );
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('global-search')), 'bayern');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(dataSource.searchCalls, 1);
    expect(dataSource.lastSearchNewestFirst, isFalse);
    expect(find.text('Relevanz (beste Treffer zuerst)'), findsOneWidget);

    await openSortMenu();
    await tester.tap(find.byKey(const Key('mail-sort-received')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(dataSource.searchCalls, 2, reason: 'the search runs again');
    expect(dataSource.lastSearchNewestFirst, isTrue);

    await openSortMenu();
    await tester.tap(find.byKey(const Key('mail-sort-sender')).last);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(dataSource.searchCalls, 3);
    expect(dataSource.lastSearchNewestFirst, isFalse);

    // Folders keep their own order.
    await tester.enterText(find.byKey(const Key('global-search')), '');
    await tester.pumpAndSettle();
    expect(find.text('Empfangsreihenfolge'), findsOneWidget);
  });

  testWidgets('writes the advanced search into the search field', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredSearchResults: const [],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.enterText(find.byKey(const Key('global-search')), 'Frist');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('advanced-search')));
    await tester.pumpAndSettle();
    expect(find.text('Erweiterte Suche'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('advanced-search-words')))
          .controller!
          .text,
      'Frist',
      reason: 'the dialog starts from the current search',
    );
    await tester.enterText(
      find.byKey(const Key('advanced-search-from')),
      'Bayern Portal',
    );
    await tester.enterText(
      find.byKey(const Key('advanced-search-subject')),
      'Bescheid',
    );
    await tester.tap(find.byKey(const Key('advanced-search-attachments')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('advanced-search-submit')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    const expected = 'Frist von:"Bayern Portal" betreff:Bescheid anhang:ja';
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('global-search')))
          .controller!
          .text,
      expected,
    );
    expect(dataSource.lastSearchQuery, expected);

    // Reset empties every field.
    await tester.tap(find.byKey(const Key('advanced-search')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('advanced-search-reset')));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('advanced-search-from')))
          .controller!
          .text,
      isEmpty,
    );
  });

  testWidgets('loads the body of a header-only catalogue result on demand', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const headerOnly = DemoMessage(
      id: 'message.catalogue',
      accountId: 'account.work',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Katalogisierter Betreff',
      preview: '',
      body: '',
      time: 'Gestern',
    );
    const loaded = DemoMessage(
      id: 'message.catalogue',
      accountId: 'account.work',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Katalogisierter Betreff',
      preview: 'Nachgeladener Inhalt',
      body: '<p>Nachgeladener Inhalt</p>',
      plainText: 'Nachgeladener Inhalt',
      time: 'Gestern',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredMessages: const [headerOnly],
      loadedMessage: loaded,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.text('Katalogisierter Betreff').first);
    await tester.pumpAndSettle();

    expect(dataSource.loadMessageContentCalls, 1);
    expect(find.textContaining('Nachgeladener Inhalt'), findsWidgets);
  });

  testWidgets('loads a cached body without readable text once on demand', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const empty = DemoMessage(
      id: 'message.empty',
      accountId: 'account.work',
      mailboxId: 'personal.inbox',
      sender: 'Newsletter',
      email: 'news@example.org',
      subject: 'Leerer Zwischenstand',
      preview: '',
      body: '<div>&nbsp;</div><img alt="Banner">',
      time: 'Gestern',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredMessages: const [empty],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.text('Leerer Zwischenstand').first);
    await tester.pumpAndSettle();
    expect(dataSource.loadMessageContentCalls, 1);

    // The server had no text either: selecting it again does not refetch.
    await tester.tap(find.text('Leerer Zwischenstand').first);
    await tester.pumpAndSettle();
    expect(dataSource.loadMessageContentCalls, 1);
  });

  testWidgets('shows that the text is loading and keeps the mail read', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const headerOnly = DemoMessage(
      id: 'message.header-only',
      accountId: 'account.work',
      mailboxId: 'personal.inbox',
      sender: 'Alex',
      email: 'alex@example.org',
      subject: 'Besprechung',
      preview: '',
      body: '',
      time: '11:09',
      unread: true,
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredMessages: const [headerOnly],
      loadedMessage: const DemoMessage(
        id: 'message.header-only',
        accountId: 'account.work',
        mailboxId: 'personal.inbox',
        sender: 'Alex',
        email: 'alex@example.org',
        subject: 'Besprechung',
        preview: 'Treffen um zehn bei Robert.',
        body: '<p>Treffen um zehn bei Robert.</p>',
        plainText: 'Treffen um zehn bei Robert.',
        time: '11:09',
        unread: true,
      ),
    )..loadMessageContentGate = Completer<void>();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    expect(find.textContaining('Elemente: 1 · Ungelesen: 1'), findsOneWidget);
    await tester.tap(find.text('Besprechung').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(dataSource.loadMessageContentCalls, 1);
    expect(find.byKey(const Key('reading-content-loading')), findsOneWidget);
    expect(find.byKey(const Key('reading-no-local-text')), findsNothing);

    dataSource.loadMessageContentGate!.complete();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reading-content-loading')), findsNothing);
    expect(find.textContaining('Treffen um zehn bei Robert.'), findsWidgets);
    expect(dataSource.updatedMessages.single.unread, isFalse);
    // The server's unread copy does not undo marking the mail read.
    expect(find.textContaining('Elemente: 1 · Ungelesen: 0'), findsOneWidget);
  });

  testWidgets('says that a mail has no text instead of fetching it again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredMessages: const [
        DemoMessage(
          id: 'message.subject-only',
          accountId: 'account.work',
          mailboxId: 'personal.inbox',
          sender: 'Alexander',
          email: 'alex@example.org',
          subject: 'Köbeck',
          preview: '',
          body: '',
          time: '17:39',
          contentComplete: true,
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Köbeck').first);
    await tester.pumpAndSettle();

    expect(dataSource.loadMessageContentCalls, 0);
    expect(find.byKey(const Key('reading-without-text')), findsOneWidget);
    expect(find.text('Diese Nachricht enthält keinen Text.'), findsOneWidget);
    expect(find.byKey(const Key('reading-no-local-text')), findsNothing);
    expect(find.text('Inhalt erneut laden'), findsNothing);
  });

  testWidgets('removes a catalogue entry whose IMAP UID vanished', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const vanished = DemoMessage(
      id: 'message.vanished',
      accountId: 'account.work',
      mailboxId: 'personal.inbox',
      sender: 'Server',
      email: 'server@example.org',
      subject: 'Inzwischen gelöscht',
      preview: '',
      body: '',
      time: 'Gestern',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredMessages: const [vanished],
      messageRemovedOnLoad: true,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.text('Inzwischen gelöscht').first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(dataSource.loadMessageContentCalls, 1);
    expect(find.text('Inzwischen gelöscht'), findsNothing);
    expect(
      find.textContaining('inzwischen auf dem IMAP-Server entfernt'),
      findsOneWidget,
    );
    expect(find.text('Nachrichteninhalt nicht verfügbar'), findsNothing);
  });

  testWidgets(
    'starts automatic IMAP synchronization for a persistent profile',
    (tester) async {
      final dataSource = RecordingMailDataSource(
        automaticSynchronization: true,
        configuredAccounts: const [
          MailAccountConfig(
            id: 'account.work',
            displayName: 'Arbeit',
            email: 'user@example.org',
            imapHost: 'imap.example.org',
            imapPort: 993,
            imapSecurity: 'tls',
            imapUsername: 'user@example.org',
            smtpHost: 'smtp.example.org',
            smtpPort: 587,
            smtpSecurity: 'starttls',
            smtpUsername: 'user@example.org',
          ),
        ],
      );

      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pumpAndSettle();

      expect(dataSource.synchronizeCalls, 1);
      expect(find.text('IMAP-Synchronisierung läuft …'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('an IMAP IDLE notification triggers background synchronization', (
    tester,
  ) async {
    final dataSource = RecordingMailDataSource(
      automaticSynchronization: true,
      configuredAccounts: const [
        MailAccountConfig(
          id: 'account.work',
          displayName: 'Arbeit',
          email: 'user@example.org',
          imapHost: 'imap.example.org',
          imapPort: 993,
          imapSecurity: 'tls',
          imapUsername: 'user@example.org',
          smtpHost: 'smtp.example.org',
          smtpPort: 587,
          smtpSecurity: 'starttls',
          smtpUsername: 'user@example.org',
        ),
      ],
      configuredFolders: const [
        MailFolder(
          id: 'account.work.inbox',
          accountId: 'account.work',
          displayName: 'INBOX',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
      configuredFavoriteFolderIds: const ['account.work.inbox'],
      configuredMessages: const [],
      idleOutcomes: const [
        MailboxIdleOutcome(idleSupported: true, changed: true),
        MailboxIdleOutcome(idleSupported: false, changed: false),
      ],
    );
    final startup = Completer<void>();
    dataSource.onCheckNewMail = (_) async {
      if (dataSource.newMailChecks.length == 1) {
        await startup.future;
        return const NewMailOutcome();
      }
      return NewMailOutcome(snapshot: await dataSource.reloadWorkspace());
    };

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pump();
    startup.complete();
    await tester.pumpAndSettle();

    expect(dataSource.waitForMailboxChangeCalls, 2);
    // One check with the synchronization at startup, one for the
    // notification, without another pass over all folders.
    expect(dataSource.newMailChecks, ['account.work', 'account.work']);
    expect(dataSource.synchronizeCalls, 1);
    expect(find.text('IMAP-Synchronisierung läuft …'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('new mail does not wait for a running synchronization', (
    tester,
  ) async {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    const inbox = MailFolder(
      id: 'account.work.inbox',
      accountId: 'account.work',
      displayName: 'INBOX',
      role: 'inbox',
      unreadCount: 0,
      totalCount: 0,
    );
    final arrived = demoMessages.first.copyWith(
      mailboxId: 'account.work.inbox',
    );
    final gate = Completer<void>();
    final dataSource = RecordingMailDataSource(
      automaticSynchronization: true,
      configuredAccounts: const [account],
      configuredFolders: const [inbox],
      configuredFavoriteFolderIds: const ['account.work.inbox'],
      configuredMessages: const [],
      synchronizeGate: gate,
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pump(const Duration(milliseconds: 100));
    // The pass over all folders hangs; the server announces nothing.
    expect(dataSource.synchronizeCalls, 1);
    expect(dataSource.newMailChecks, hasLength(1));
    expect(find.text(arrived.subject), findsNothing);

    dataSource.reloadedMessages = [arrived];
    dataSource.onCheckNewMail = (_) async =>
        NewMailOutcome(snapshot: await dataSource.reloadWorkspace());
    await tester.pump(const Duration(minutes: 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(dataSource.newMailChecks, hasLength(2));
    expect(dataSource.synchronizeCalls, 1);
    expect(find.text(arrived.subject), findsWidgets);

    gate.complete();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows a readable startup error', (tester) async {
    await tester.pumpWidget(const StartupFailureApp(message: 'database error'));

    expect(find.text('MAICENTA konnte nicht gestartet werden'), findsOneWidget);
    expect(find.text('database error'), findsOneWidget);
  });

  testWidgets('explains a profile written by a newer version', (tester) async {
    // Same wording as ApplicationError::ProfileNewerThanApp in the Rust core.
    await tester.pumpWidget(
      const StartupFailureApp(
        message:
            'profile schema 20 was written by a newer MAICENTA version; '
            'this version supports up to schema 19',
      ),
    );

    expect(
      find.text('Profil stammt aus einer neueren Version'),
      findsOneWidget,
    );
    expect(find.textContaining('Deine Daten sind unverändert'), findsOneWidget);
    expect(
      find.byKey(const Key('startup-download-current-version')),
      findsOneWidget,
    );
    expect(
      find.text('Profilschema 20, diese Version unterstützt bis Schema 19.'),
      findsOneWidget,
    );
    expect(find.text('MAICENTA konnte nicht gestartet werden'), findsNothing);
  });

  test('recognizes only the newer-profile error', () {
    final failure = NewerProfileFailure.tryParse(
      'storage error: profile schema 18 was written by a newer MAICENTA '
      'version; this version supports up to schema 16',
    );
    expect(failure?.profileSchema, 18);
    expect(failure?.supportedSchema, 16);
    expect(
      NewerProfileFailure.tryParse(
        'storage error: database schema 18 is newer than supported schema 16',
      ),
      isNull,
    );
    expect(NewerProfileFailure.tryParse('database error'), isNull);
  });

  testWidgets('opens desktop rich text compose window', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    expect(_windowTitle(tester), 'Neue E-Mail');
    expect(find.text('Text formatieren'), findsOneWidget);
    expect(find.byKey(const Key('classic-compose-tabs')), findsOneWidget);
    expect(find.byKey(const Key('classic-compose-tabs')), findsOneWidget);
    expect(find.byKey(const Key('classic-compose-ribbon')), findsOneWidget);
    expect(find.byKey(const Key('classic-compose-envelope')), findsOneWidget);
    expect(
      find.byKey(const Key('classic-compose-editor-area')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('classic-compose-status-bar')), findsOneWidget);
    expect(find.byType(QuillSimpleToolbar), findsOneWidget);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const Key('compose-send-label'))).height,
      lessThanOrEqualTo(20),
    );

    await tester.tap(find.byKey(const Key('compose-tab-Optionen')));
    await tester.pump();
    expect(find.byKey(const Key('compose-ribbon-cc')), findsOneWidget);
    expect(find.byKey(const Key('compose-ribbon-bcc')), findsOneWidget);
    expect(find.byType(QuillSimpleToolbar), findsNothing);
    await tester.tap(find.byKey(const Key('compose-ribbon-cc')));
    await tester.pump();
    expect(find.byKey(const Key('compose-cc')), findsOneWidget);

    await tester.tap(find.byKey(const Key('compose-tab-Text formatieren')));
    await tester.pump();
    expect(find.byType(QuillSimpleToolbar), findsOneWidget);

    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pump();
    expect(
      find.text('Bitte mindestens einen Empfänger angeben.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('floating-window-close')).last);
    await tester.pumpAndSettle();
  });

  testWidgets('adds native desktop file drops as compose attachments', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    final target = tester.widget<DropTarget>(
      find.byKey(const Key('compose-file-drop-target')),
    );
    target.onDragEntered?.call(
      DropEventDetails(localPosition: Offset.zero, globalPosition: Offset.zero),
    );
    await tester.pump();
    expect(find.byKey(const Key('compose-file-drop-overlay')), findsOneWidget);

    final droppedFile = DropItemFile.fromData(
      Uint8List(42),
      path: '/tmp/proposal.pdf',
      name: 'proposal.pdf',
    );
    expect(await droppedFile.length(), 42);
    expect(droppedFile.path, '/tmp/proposal.pdf');
    target.onDragDone?.call(
      DropDoneDetails(
        files: [droppedFile],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    expect(find.textContaining('proposal.pdf'), findsOneWidget);
    expect(
      find.byKey(const Key('classic-compose-attachments')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('compose-file-drop-overlay')), findsNothing);
  });

  testWidgets('wraps many attachments onto further rows', (tester) async {
    tester.view.physicalSize = const Size(1100, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    final target = tester.widget<DropTarget>(
      find.byKey(const Key('compose-file-drop-target')),
    );
    target.onDragDone?.call(
      DropDoneDetails(
        files: [
          for (var index = 0; index < 10; index++)
            DropItemFile.fromData(
              Uint8List(42),
              path: '/tmp/Rechnung-$index.pdf',
              name: index == 3
                  ? 'Ein sehr langer Dateiname, der allein schon breiter wäre '
                        'als die halbe Zeile des Fensters und deshalb gekürzt '
                        'wird.pdf'
                  : 'Rechnung-$index.pdf',
            ),
        ],
        localPosition: Offset.zero,
        globalPosition: Offset.zero,
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    final area = tester.getRect(
      find.byKey(const Key('classic-compose-attachments')),
    );
    final first = tester.getRect(find.byKey(const Key('compose-attachment-0')));
    final last = tester.getRect(find.byKey(const Key('compose-attachment-9')));
    expect(last.top, greaterThan(first.bottom), reason: 'a further row');
    for (var index = 0; index < 10; index++) {
      final tile = tester.getRect(find.byKey(Key('compose-attachment-$index')));
      expect(tile.right, lessThanOrEqualTo(area.right), reason: 'tile $index');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('saves a compose window directly as a local draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource();

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'Schneller Entwurf',
    );
    await tester.tap(find.byKey(const Key('compose-quick-save-draft')));
    await tester.pumpAndSettle();

    expect(dataSource.savedMessages, hasLength(1));
    expect(
      dataSource.savedMessages.single.message.subject,
      'Schneller Entwurf',
    );
    expect(dataSource.savedMessages.single.message.draft, isTrue);
  });

  testWidgets('pushes a saved online draft to its IMAP account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    const folders = [
      MailFolder(
        id: 'account.work.inbox',
        accountId: 'account.work',
        displayName: 'INBOX',
        role: 'inbox',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'account.work.drafts',
        accountId: 'account.work',
        displayName: 'Drafts',
        role: 'drafts',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'account.work.sent',
        accountId: 'account.work',
        displayName: 'Sent',
        role: 'sent',
        unreadCount: 0,
        totalCount: 0,
      ),
    ];
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: folders,
      configuredMessages: const [],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'Synchronisierter Entwurf',
    );
    await tester.tap(find.byKey(const Key('compose-quick-save-draft')));
    await tester.pumpAndSettle();

    expect(dataSource.savedMessages.single.draft, isTrue);
    expect(dataSource.draftSynchronizeCalls, 1);
    expect(dataSource.draftSynchronizedAccountIds, ['account.work']);
    expect(
      find.text('Der Entwurf wurde lokal und im IMAP-Konto gespeichert.'),
      findsOneWidget,
    );
  });

  testWidgets('renders sanitized HTML mail in the reading pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.scrollUntilVisible(
      find.text('Open Source Weekly').first,
      300,
      scrollable: find.byType(Scrollable).at(1),
    );
    await tester.tap(find.text('Open Source Weekly').first);
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Sichere HTML-Ansicht · Skripte und externe Inhalte sind blockiert',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('sanitized-html-body')), findsOneWidget);
    expect(find.textContaining('Local-first software'), findsWidgets);
  });

  test('external mail images require explicit consent', () {
    var allowed = false;
    final factory = SafeMailWidgetFactory(allowRemoteImages: () => allowed);
    const encoded =
        'https%3A%2F%2Fimages.example.org%2Fnewsletter.png%3Fid%3D42';
    const inertUrl = '$blockedRemoteImageScheme$encoded';

    expect(factory.imageProviderFromNetwork(inertUrl), isNull);
    allowed = true;
    final provider = factory.imageProviderFromNetwork(inertUrl);

    expect(provider, isA<NetworkImage>());
    expect(
      (provider! as NetworkImage).url,
      'https://images.example.org/newsletter.png?id=42',
    );
    expect(
      hasUnresolvedMessageImages('<p>Text</p><img alt="Altes Bild">'),
      isTrue,
    );
  });

  testWidgets('offers external images for an image-only remote message', (
    tester,
  ) async {
    const message = DemoMessage(
      id: 'message.remote-image',
      accountId: 'account.remote',
      mailboxId: 'account.remote.spam',
      sender: 'Newsletter',
      email: 'news@example.org',
      subject: 'Nur ein Bild',
      preview: '',
      body:
          '<img alt="Newsletter" src="maicenta-blocked-image:https%3A%2F%2Fimages.example.org%2Fmail.png">',
      time: 'Jetzt',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (_) {},
            zoom: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reading-load-external-content')), findsOne);
    expect(find.text('Bilder laden'), findsOneWidget);
    expect(
      find.textContaining('möglicherweise nur aus externen Bildern'),
      findsOneWidget,
    );
  });

  testWidgets('shows and opens a locally stored attachment', (tester) async {
    MailAttachmentData? selectedAttachment;
    const attachment = MailAttachmentData(
      id: 'attachment.test',
      fileName: 'Angebot.pdf',
      contentType: 'application/pdf',
      sizeBytes: 2048,
      availableLocally: true,
    );
    const message = DemoMessage(
      id: 'message.test',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Angebot',
      preview: 'Im Anhang',
      body: '<p>Im Anhang</p>',
      time: 'Jetzt',
      hasAttachment: true,
      attachments: [attachment],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (value) => selectedAttachment = value,
            zoom: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Angebot.pdf'), findsOneWidget);
    expect(find.text('application/pdf · 2.0 KB'), findsOneWidget);
    // Right under the header, before the text of the mail.
    expect(
      tester
          .getTopLeft(
            find.byKey(const Key('message-attachment-attachment.test')),
          )
          .dy,
      lessThan(
        tester.getTopLeft(find.byKey(const Key('sanitized-html-body'))).dy,
      ),
    );
    await tester.tap(
      find.byKey(const Key('message-attachment-attachment.test')),
    );
    expect(selectedAttachment, same(attachment));
  });

  group('text and links in a mail', () {
    DemoMessage mailWith(String body) => DemoMessage(
      id: 'message.links',
      mailboxId: 'work.inbox',
      accountId: 'account.work',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Links',
      preview: '',
      body: body,
      plainText: 'Text',
      time: 'Jetzt',
    );
    Future<void> pumpPane(
      WidgetTester tester,
      String body, {
      MailLinkActions? actions,
    }) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ReadingPane(
              message: mailWith(body),
              onReply: () {},
              onForward: () {},
              onEditDraft: () {},
              onSaveAttachment: (_) {},
              linkActions: actions,
              zoom: 1,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    String? recordClipboard(WidgetTester tester, void Function(String?) set) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            set((call.arguments as Map)['text'] as String?);
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      return null;
    }

    Finder richText(String text) => find.descendant(
      of: find.byKey(const Key('sanitized-html-body')),
      matching: find.text(text, findRichText: true),
    );
    // A paragraph spans the pane; its short text sits at the left.
    Offset onText(WidgetTester tester, String text) =>
        tester.getRect(richText(text)).centerLeft + const Offset(8, 0);

    testWidgets('selects text with the mouse in deeply nested tables', (
      tester,
    ) async {
      String? copied;
      recordClipboard(tester, (text) => copied = text);
      var body = '<p>Sehr geehrter Herr</p>';
      for (var depth = 0; depth < 8; depth++) {
        body =
            '<table width="100%"><tr><td align="center">$body</td></tr></table>';
      }
      await pumpPane(tester, body);

      final rect = tester.getRect(richText('Sehr geehrter Herr'));
      final drag = await tester.startGesture(
        rect.centerLeft + const Offset(1, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await drag.moveTo(rect.center);
      await tester.pump();
      await drag.moveTo(rect.centerRight - const Offset(1, 0));
      await tester.pump();
      await drag.up();
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
      await tester.pumpAndSettle();

      expect(copied, 'Sehr geehrter Herr');
    });

    testWidgets('opens web links outside and mailto links in a new mail', (
      tester,
    ) async {
      final launched = <Uri>[];
      final composed = <(String, String?)>[];
      await pumpPane(
        tester,
        '<p><a href="https://example.org/flyer">Flyer</a></p>'
        '<p><a href="mailto:info@example.org?subject=Frage">Schreiben</a></p>'
        '<p><a href="javascript:alert(1)">Skript</a></p>',
        actions: MailLinkActions(
          composeTo: (to, subject) async => composed.add((to, subject)),
          launch: (uri) async {
            launched.add(uri);
            return true;
          },
        ),
      );

      await tester.tapAt(onText(tester, 'Flyer'));
      await tester.pumpAndSettle();
      expect(launched, [Uri.parse('https://example.org/flyer')]);

      await tester.tapAt(onText(tester, 'Schreiben'));
      await tester.pumpAndSettle();
      expect(composed, [('info@example.org', 'Frage')]);

      await tester.tapAt(onText(tester, 'Skript'));
      await tester.pumpAndSettle();
      expect(launched, hasLength(1), reason: 'other schemes stay blocked');
      expect(find.textContaining('aus Sicherheitsgründen'), findsOneWidget);
    });

    testWidgets('opens web addresses written in a plain-text mail', (
      tester,
    ) async {
      final launched = <Uri>[];
      await pumpPane(
        tester,
        '<div style="font-family:Arial">Hallo,<br>'
        'https://example.org/plan?a=1&amp;b=2<br>Gruß</div>',
        actions: MailLinkActions(
          composeTo: (to, subject) async {},
          launch: (uri) async {
            launched.add(uri);
            return true;
          },
        ),
      );

      // The address is the middle of three lines.
      await tester.tapAt(
        onText(tester, 'Hallo,\nhttps://example.org/plan?a=1&b=2\nGruß'),
      );
      await tester.pumpAndSettle();

      expect(launched, [Uri.parse('https://example.org/plan?a=1&b=2')]);
    });

    testWidgets('shows the target on hover and copies a link on right-click', (
      tester,
    ) async {
      String? copied;
      recordClipboard(tester, (text) => copied = text);
      await pumpPane(
        tester,
        '<p><a href="https://example.org/flyer">Flyer</a></p>',
      );
      final link = onText(tester, 'Flyer');

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(link);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const Key('mail-link-target')),
          matching: find.text('https://example.org/flyer'),
        ),
        findsOneWidget,
      );

      await tester.tapAt(link, buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(find.text('Link öffnen'), findsOneWidget);
      await tester.tap(find.byKey(const Key('mail-link-copy')));
      await tester.pumpAndSettle();
      expect(copied, 'https://example.org/flyer');
      expect(find.text('Link kopiert'), findsOneWidget);
    });
  });

  testWidgets('keeps a compact reading pane scrollable without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(312, 462);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const attachments = [
      MailAttachmentData(
        id: 'attachment.one',
        fileName: 'Eins.pdf',
        contentType: 'application/pdf',
        sizeBytes: 1024,
        availableLocally: true,
      ),
      MailAttachmentData(
        id: 'attachment.two',
        fileName: 'Zwei.pdf',
        contentType: 'application/pdf',
        sizeBytes: 2048,
        availableLocally: true,
      ),
      MailAttachmentData(
        id: 'attachment.three',
        fileName: 'Drei.pdf',
        contentType: 'application/pdf',
        sizeBytes: 3072,
        availableLocally: true,
      ),
      MailAttachmentData(
        id: 'attachment.four',
        fileName: 'Vier.pdf',
        contentType: 'application/pdf',
        sizeBytes: 4096,
        availableLocally: true,
      ),
      MailAttachmentData(
        id: 'attachment.five',
        fileName: 'Fünf.pdf',
        contentType: 'application/pdf',
        sizeBytes: 5120,
        availableLocally: true,
      ),
    ];
    const message = DemoMessage(
      id: 'message.compact-draft',
      mailboxId: 'personal.drafts',
      sender: 'Entwurf',
      email: 'draft@maicenta.local',
      subject: 'Kompakter Entwurf',
      preview: 'Entwurfstext',
      body: '<p>Ein Entwurf mit mehreren Anhängen.</p>',
      time: 'Jetzt',
      hasAttachment: true,
      attachments: attachments,
      draft: true,
      editableDraft: true,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (_) {},
            zoom: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byKey(const Key('reading-pane-scroll')), findsOneWidget);
    await tester.drag(
      find.byKey(const Key('reading-pane-scroll')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fünf.pdf'), findsOneWidget);
  });

  testWidgets('selecting text scrolls the mail along', (tester) async {
    tester.view.physicalSize = const Size(900, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final paragraphs = [
      for (var index = 0; index < 60; index++)
        '<p>Absatz $index mit etwas Text zum Markieren.</p>',
    ].join();
    final message = DemoMessage(
      id: 'message.long',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Lange Mail',
      preview: 'Absatz 0',
      body: paragraphs,
      plainText: 'Absatz 0',
      time: 'Heute',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (_) {},
            zoom: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byKey(const Key('reading-pane-scroll')),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    expect(position.pixels, 0);

    final start = tester.getTopLeft(
      find.textContaining('Absatz 0 ', findRichText: true),
    );
    final bottom = tester
        .getBottomLeft(find.byKey(const Key('reading-pane-scroll')))
        .dy;
    final gesture = await tester.startGesture(
      start + const Offset(2, 6),
      kind: PointerDeviceKind.mouse,
      buttons: kPrimaryMouseButton,
    );
    await tester.pump();
    for (var step = 1; step <= 10; step++) {
      await gesture.moveTo(
        Offset(start.dx + 40, start.dy + (bottom + 30 - start.dy) * step / 10),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Held below the edge, the mail keeps scrolling.
    for (var frame = 0; frame < 40; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final scrolled = position.pixels;
    expect(scrolled, greaterThan(100));

    // Turning the wheel while selecting moves on and stays there.
    await gesture.moveTo(Offset(start.dx + 40, bottom - 40));
    await tester.pump();
    final wheel = TestPointer(2, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      wheel.hover(Offset(start.dx + 40, bottom - 40)),
    );
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 120)));
    for (var frame = 0; frame < 10; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(position.pixels, greaterThanOrEqualTo(scrolled));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('marks a server-backed attachment for on-demand download', (
    tester,
  ) async {
    const attachment = MailAttachmentData(
      id: 'attachment.server',
      fileName: 'Archiv.zip',
      contentType: 'application/zip',
      sizeBytes: 4096,
      availableLocally: false,
    );
    const message = DemoMessage(
      id: 'message.server',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Archiv',
      preview: 'Auf dem Server',
      body: '<p>Archiv</p>',
      time: 'Jetzt',
      hasAttachment: true,
      attachments: [attachment],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (_) {},
            zoom: 1,
          ),
        ),
      ),
    );

    expect(find.text('application/zip · 4.0 KB · Auf Server'), findsOneWidget);
    await tester.tap(
      find.byKey(const Key('message-attachment-menu-attachment.server')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Vom Server laden und speichern …'), findsOneWidget);
  });

  testWidgets('renders a resolved inline image from memory', (tester) async {
    const message = DemoMessage(
      id: 'message.inline-image',
      mailboxId: 'personal.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Inline image',
      preview: 'Logo',
      body:
          '<p>Logo:</p><img alt="Logo" src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=">',
      time: 'Jetzt',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadingPane(
            message: message,
            onReply: () {},
            onForward: () {},
            onEditDraft: () {},
            onSaveAttachment: (_) {},
            zoom: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
  });

  testWidgets('prefills reply recipient and subject', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('reading-reply')));
    await tester.pumpAndSettle();

    final recipient = tester.widget<TextField>(
      find.byKey(const Key('compose-to')),
    );
    final subject = tester.widget<TextField>(
      find.byKey(const Key('compose-subject')),
    );
    expect(recipient.controller?.text, 'hello@maicenta.local');
    expect(subject.controller?.text, 'Re: Willkommen bei MAICENTA');

    await tester.tap(find.byKey(const Key('floating-window-close')).last);
    await tester.pumpAndSettle();
  });

  testWidgets('archives and flags messages using ribbon actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    final followUp = find.byKey(const Key('folder-virtual.flagged'));
    // The demo data already holds one flagged mail.
    expect(
      find.descendant(of: followUp, matching: find.text('1')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('ribbon-action-Nachverfolgen')));
    await tester.pump();
    expect(dataSource.updatedMessages.single.flagged, isTrue);
    expect(
      find.descendant(of: followUp, matching: find.text('2')),
      findsOneWidget,
    );
    await tester.tap(followUp);
    await tester.pump();
    expect(find.text('Willkommen bei MAICENTA'), findsWidgets);

    await tester.tap(find.byKey(const Key('ribbon-action-Archivieren')));
    await tester.pump();
    expect(dataSource.updatedMessages.last.mailboxId, 'personal.archive');

    await tester.tap(find.byKey(const Key('folder-personal.archive')));
    await tester.pump();
    expect(find.text('Willkommen bei MAICENTA'), findsWidgets);
  });

  testWidgets('stores a composed message in the local sent folder', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-to')),
      'anna@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'Lokale Testnachricht',
    );
    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    expect(find.text('Gesendet'), findsWidgets);
    expect(find.text('Lokale Testnachricht'), findsWidgets);
    expect(
      find.text('Die Nachricht wurde lokal unter „Gesendet“ abgelegt.'),
      findsOneWidget,
    );
    expect(dataSource.savedMessages.single.message.mailboxId, 'personal.sent');
    expect(dataSource.savedMessages.single.draft, isFalse);
  });

  testWidgets('suggests addresses mail went to and forgets them on X', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource()
      ..storedRecipientSuggestions = [
        const RecipientSuggestion(
          address: 'olga@example.net',
          name: 'Olga Alt',
          lastUsedMs: 1,
          uses: 1,
        ),
      ];
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-to')),
      'Clara Neu <clara@example.net>',
    );
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'Hallo Clara',
    );
    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    expect(dataSource.storedRecipientSuggestions.map((item) => item.address), [
      'clara@example.net',
      'olga@example.net',
    ]);

    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compose-to')));
    await tester.enterText(find.byKey(const Key('compose-to')), 'cl');
    await tester.pumpAndSettle();
    expect(find.text('Clara Neu'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('recipient-forget-clara@example.net')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clara Neu'), findsNothing);
    expect(dataSource.storedRecipientSuggestions.map((item) => item.address), [
      'olga@example.net',
    ]);

    // Contacts are suggested as well, without an X.
    await tester.enterText(find.byKey(const Key('compose-to')), 'jon');
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('recipient-suggestion-jonas@example.org')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('recipient-forget-jonas@example.org')),
      findsNothing,
    );

    await tester.enterText(find.byKey(const Key('compose-to')), 'alt');
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const Key('recipient-suggestion-olga@example.net')),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('compose-to')))
          .controller
          ?.text,
      'Olga Alt <olga@example.net>; ',
    );
  });

  testWidgets('passes To, Cc and Bcc to the configured SMTP account', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      senderName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    const secondAccount = MailAccountConfig(
      id: 'account.private',
      displayName: 'Privat',
      email: 'private@example.org',
      imapHost: 'imap.private.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'private@example.org',
      smtpHost: 'smtp.private.example.org',
      smtpPort: 465,
      smtpSecurity: 'tls',
      smtpUsername: 'private@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account, secondAccount],
      configuredFolders: const [
        MailFolder(
          id: 'account.work.inbox',
          accountId: 'account.work',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'account.work.sent',
          accountId: 'account.work',
          displayName: 'Gesendet',
          role: 'sent',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'account.private.inbox',
          accountId: 'account.private',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'account.private.sent',
          accountId: 'account.private',
          displayName: 'Gesendet',
          role: 'sent',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    expect(find.text('Arbeit'), findsOneWidget);
    expect(find.text('Privat'), findsOneWidget);
    expect(find.text('2 Mailkonten verbunden'), findsOneWidget);
    expect(find.text('Lokaler Online-Modus'), findsOneWidget);
    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();
    expect(dataSource.synchronizeCalls, 1);
    await tester.tap(find.byKey(const Key('ribbon-tab-Start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    expect(find.text('Arbeit <user@example.org>'), findsOneWidget);
    await tester.tap(find.byKey(const Key('compose-from')));
    await tester.pumpAndSettle();
    // Without a sender name, the address alone is what recipients see.
    await tester.tap(find.text('private@example.org').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-to')),
      'anna@example.org; second@example.org',
    );
    await tester.tap(find.byKey(const Key('compose-show-cc')));
    await tester.tap(find.byKey(const Key('compose-show-bcc')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('compose-cc')),
      'copy@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('compose-bcc')),
      'hidden@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'SMTP-Empfängertest',
    );
    await tester.tap(find.byKey(const Key('compose-importance')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    expect(dataSource.sentEnvelopes, hasLength(1));
    expect(dataSource.sentEnvelopes.single.accountId, 'account.private');
    expect(dataSource.sentEnvelopes.single.to, [
      'anna@example.org',
      'second@example.org',
    ]);
    expect(dataSource.sentEnvelopes.single.cc, ['copy@example.org']);
    expect(dataSource.sentEnvelopes.single.bcc, ['hidden@example.org']);
    expect(dataSource.sentEnvelopes.single.highImportance, isTrue);
    expect(dataSource.sentEnvelopes.single.htmlText, contains('<html>'));
    expect(
      dataSource.savedMessages.single.message.mailboxId,
      'account.private.sent',
    );
  });

  testWidgets('pastes a copied image into the text and sends it along', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final png = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
    );
    var clipboardImage = png;
    final previousReader = readClipboardImage;
    readClipboardImage = () async => clipboardImage;
    addTearDown(() => readClipboardImage = previousReader);
    // The copied image comes without text.
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: const [
        MailFolder(
          id: 'account.work.inbox',
          accountId: 'account.work',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'account.work.sent',
          accountId: 'account.work',
          displayName: 'Gesendet',
          role: 'sent',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-to')),
      'anna@example.org',
    );
    await tester.enterText(find.byKey(const Key('compose-subject')), 'Bild');
    final controller = tester
        .widget<QuillEditor>(find.byKey(const Key('compose-editor')))
        .controller;

    // ignore: experimental_member_use
    await controller.clipboardPaste();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('compose-inline-image')), findsOneWidget);

    clipboardImage = Uint8List(maxComposeImageBytes + 1)..setRange(0, 8, png);
    // ignore: experimental_member_use
    await controller.clipboardPaste();
    await tester.pumpAndSettle();
    expect(
      find.text('Das Bild ist größer als 10 MiB und wurde nicht eingefügt.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('compose-inline-image')), findsOneWidget);

    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    final sent = dataSource.sentInlineImages.single.single;
    expect(sent.contentType, 'image/png');
    expect(sent.bytes, png);
    expect(
      dataSource.sentEnvelopes.single.htmlText,
      contains('src="cid:${sent.contentId}"'),
    );
    expect(
      dataSource.savedInlineImages.single.single.contentId,
      sent.contentId,
    );
    expect(
      dataSource.savedMessages.single.plainText,
      isNot(contains('\uFFFC')),
    );
  });

  testWidgets('opens a local draft for editing and sends the same message', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    const attachment = MailAttachmentData(
      id: 'attachment.draft',
      fileName: 'Plan.pdf',
      contentType: 'application/pdf',
      sizeBytes: 2048,
      availableLocally: true,
    );
    const draft = DemoMessage(
      id: 'local.draft.test',
      accountId: 'account.work',
      mailboxId: 'account.work.drafts',
      sender: 'Entwurf',
      email: 'user@example.org',
      subject: 'Bearbeitbarer Entwurf',
      preview: 'Persistierter Inhalt',
      body: '<p><strong>Persistierter Inhalt</strong></p>',
      plainText: 'Persistierter Inhalt',
      time: 'Jetzt',
      flagged: true,
      hasAttachment: true,
      attachments: [attachment],
      draft: true,
      editableDraft: true,
      draftTo: 'anna@example.org',
      draftCc: 'copy@example.org',
      editorDeltaJson:
          '[{"insert":"Persistierter Inhalt","attributes":{"bold":true}},{"insert":"\\n"}]',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: const [
        MailFolder(
          id: 'account.work.drafts',
          accountId: 'account.work',
          displayName: 'Entwürfe',
          role: 'drafts',
          unreadCount: 0,
          totalCount: 1,
        ),
        MailFolder(
          id: 'account.work.sent',
          accountId: 'account.work',
          displayName: 'Gesendet',
          role: 'sent',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
      configuredMessages: const [draft],
    );

    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    expect(find.byKey(const Key('reading-edit-draft')), findsOneWidget);
    expect(find.byKey(const Key('reading-reply')), findsNothing);
    expect(
      find.byKey(const Key('ribbon-action-Entwurf bearbeiten')),
      findsOneWidget,
    );

    await tester.tap(find.byType(MessageTile).first);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.tap(find.byType(MessageTile).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('classic-message-tabs')), findsNothing);
    expect(find.byKey(const Key('classic-compose-tabs')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('compose-to')))
          .controller
          ?.text,
      'anna@example.org',
    );
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('compose-cc')))
          .controller
          ?.text,
      'copy@example.org',
    );
    expect(find.text('Plan.pdf'), findsOneWidget);

    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    expect(dataSource.sentEnvelopes.single.storedAttachmentIds, [
      'attachment.draft',
    ]);
    expect(dataSource.savedMessages.single.message.id, 'local.draft.test');
    expect(dataSource.savedMessages.single.message.draft, isFalse);
    expect(
      dataSource.savedMessages.single.message.mailboxId,
      'account.work.sent',
    );
    expect(dataSource.savedMessages.single.retainedAttachmentIds, [
      'attachment.draft',
    ]);
  });

  testWidgets('removes a configured account after confirmation', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-row-account.work')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-delete-account.work')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-delete-confirm')));
    await tester.pumpAndSettle();

    expect(dataSource.deletedAccountIds, ['account.work']);
    expect(
      find.text(
        '„Arbeit“ und seine Zugangsdaten wurden aus dem Profil entfernt.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'hides an account at once and removes it after the running sync stops',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const account = MailAccountConfig(
        id: 'account.work',
        displayName: 'Arbeit',
        email: 'user@example.org',
        imapHost: 'imap.example.org',
        imapPort: 993,
        imapSecurity: 'tls',
        imapUsername: 'user@example.org',
        smtpHost: 'smtp.example.org',
        smtpPort: 587,
        smtpSecurity: 'starttls',
        smtpUsername: 'user@example.org',
      );
      const workInbox = MailFolder(
        id: 'account.work.inbox',
        accountId: 'account.work',
        displayName: 'INBOX',
        role: 'inbox',
        unreadCount: 0,
        totalCount: 0,
      );
      final gate = Completer<void>();
      final dataSource = RecordingMailDataSource(
        configuredAccounts: const [account],
        configuredFolders: const [...demoFolders, workInbox],
        synchronizeGate: gate,
      );
      await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
      await tester.pump();
      expect(
        find.byKey(const Key('folder-account.work.inbox')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
      await tester.pump();
      expect(dataSource.synchronizeCalls, 1);

      await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('ribbon-action-Kontoeinstellungen')),
      );
      // The status bar animates while the pass runs, so settle by time.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('account-delete-account.work')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.byKey(const Key('account-delete-confirm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // The account is gone from the UI at once; the profile still waits for
      // the synchronization, which was asked to stop.
      expect(find.byKey(const Key('folder-account.work.inbox')), findsNothing);
      expect(dataSource.synchronizationStopRequests, 1);
      expect(dataSource.deletedAccountIds, isEmpty);

      gate.complete();
      await tester.pumpAndSettle();
      // The snapshot of the stopped pass still listed the account; it stays
      // hidden, and the removal follows right after the pass.
      expect(dataSource.deletedAccountIds, ['account.work']);
      expect(find.byKey(const Key('folder-account.work.inbox')), findsNothing);
      // Notices queue behind earlier snack bars, so poll frame by frame.
      final removedNotice = find.text(
        '„Arbeit“ und seine Zugangsdaten wurden aus dem Profil entfernt.',
      );
      for (
        var frame = 0;
        frame < 60 && removedNotice.evaluate().isEmpty;
        frame++
      ) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(removedNotice, findsOneWidget);
    },
  );

  testWidgets('toggles reading pane and offline mode from ribbon tabs', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaicentaApp());
    expect(find.byKey(const Key('sanitized-html-body')), findsOneWidget);
    await tester.tap(find.byKey(const Key('ribbon-tab-Ansicht')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Lesebereich')));
    await tester.pump();
    expect(find.byKey(const Key('sanitized-html-body')), findsNothing);

    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Online arbeiten')));
    await tester.pump();
    expect(find.text('Lokaler Online-Modus'), findsOneWidget);
  });

  testWidgets('opens password-protected profile transfer choices', (
    tester,
  ) async {
    await tester.pumpWidget(const MaicentaApp());
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Import/Export')));
    await tester.pumpAndSettle();

    expect(find.text('Profil sichern oder wiederherstellen'), findsOneWidget);
    expect(find.text('Importieren'), findsOneWidget);
    expect(find.text('Sicherung erstellen'), findsOneWidget);
    expect(find.textContaining('Zugangsdaten'), findsOneWidget);
  });

  testWidgets('creates and completes a local task', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Aufgaben')));
    await tester.pump();
    expect(find.text('Alle Aufgaben'), findsWidgets);
    expect(find.textContaining('offene Aufgaben'), findsWidgets);

    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    expect(find.text('Neue Aufgabe'), findsNWidgets(2));
    await tester.enterText(
      find.byKey(const Key('task-title')),
      'Interaktionen prüfen',
    );
    await tester.enterText(
      find.byKey(const Key('task-due-date')),
      formatDate(DateTime.now()),
    );
    await tester.enterText(
      find.byKey(const Key('task-description')),
      'Alle Dialoge durchklicken.',
    );
    await tester.tap(find.byKey(const Key('task-save')));
    await tester.pumpAndSettle();

    expect(dataSource.savedTasks, hasLength(1));
    final saved = dataSource.savedTasks.single;
    expect(saved.title, 'Interaktionen prüfen');
    expect(saved.description, 'Alle Dialoge durchklicken.');
    expect(saved.dueAt, isNotNull);
    expect(saved.done, isFalse);
    // The new task is selected: list row and detail pane both show it.
    expect(find.text('Interaktionen prüfen'), findsNWidgets(2));
    expect(find.text('Alle Dialoge durchklicken.'), findsOneWidget);

    await tester.tap(find.byKey(Key('task-check-${saved.id}')));
    await tester.pumpAndSettle();
    expect(dataSource.savedTasks, hasLength(2));
    expect(dataSource.savedTasks.last.done, isTrue);
    expect(dataSource.savedTasks.last.completedAt, isNotNull);
    expect(find.text('Erneut öffnen'), findsOneWidget);

    await tester.tap(find.byKey(const Key('task-filter-completed')));
    await tester.pump();
    expect(find.text('Interaktionen prüfen'), findsNWidgets(2));
    expect(find.text('IMAP-Testkonto vorbereiten'), findsNothing);
  });

  testWidgets('adds a task through quick entry and deletes it', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource(configuredTasks: []);
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Aufgaben')));
    await tester.pump();
    expect(find.text('Keine Aufgaben in dieser Liste.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('task-quick-add')),
      'Rechnung schreiben',
    );
    await tester.tap(find.byKey(const Key('task-quick-add-submit')));
    await tester.pumpAndSettle();
    expect(dataSource.savedTasks, hasLength(1));
    final saved = dataSource.savedTasks.single;
    expect(saved.title, 'Rechnung schreiben');
    expect(find.text('Rechnung schreiben'), findsNWidgets(2));

    // Editing through the task window changes priority and reminder.
    await tester.tap(find.byKey(const Key('task-edit')));
    await tester.pumpAndSettle();
    expect(_windowTitle(tester), 'Rechnung schreiben');
    await tester.tap(find.byKey(const Key('task-priority')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoch').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('task-reminder-enabled')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('task-reminder-date')),
      formatDate(DateTime.now().add(const Duration(days: 1))),
    );
    await tester.enterText(
      find.byKey(const Key('task-reminder-time')),
      '08:30',
    );
    await tester.tap(find.byKey(const Key('task-save')));
    await tester.pumpAndSettle();
    expect(dataSource.savedTasks.last.priority, TaskPriority.high);
    expect(dataSource.savedTasks.last.reminderAt?.hour, 8);
    expect(dataSource.savedTasks.last.reminderAt?.minute, 30);
    expect(find.textContaining('08:30'), findsOneWidget);

    await tester.tap(find.byKey(const Key('task-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(dataSource.deletedTaskIds, [saved.id]);
    expect(find.text('Rechnung schreiben'), findsNothing);
    expect(find.text('Keine Aufgabe ausgewählt.'), findsOneWidget);
  });

  testWidgets('creates a contact with several details and composes to it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource();
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Kontakte')));
    await tester.pump();
    expect(find.text('Anna Schneider'), findsOneWidget);
    expect(find.text('3 Kontakte'), findsWidgets);

    // Selecting a demo contact shows the full card.
    await tester.tap(find.byKey(const Key('contact-row-demo.contact.anna')));
    await tester.pump();
    expect(find.byKey(const Key('contact-detail-name')), findsOneWidget);
    expect(find.text('anna@example.org'), findsWidgets);
    expect(find.text('+49 170 1234567'), findsOneWidget);
    expect(find.textContaining('10115 Berlin'), findsOneWidget);

    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    expect(find.text('Neuer Kontakt'), findsNWidgets(2));
    await tester.enterText(
      find.byKey(const Key('contact-name')),
      'Lena Fischer',
    );
    await tester.enterText(
      find.byKey(const Key('contact-company')),
      'Fischer GmbH',
    );
    await tester.enterText(
      find.byKey(const Key('contact-email-0')),
      'lena@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('contact-phone-0')),
      '+49 40 123456',
    );
    await tester.ensureVisible(find.byKey(const Key('contact-add-address')));
    await tester.tap(find.byKey(const Key('contact-add-address')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('contact-address-street-0')),
      'Hafenweg 2',
    );
    await tester.enterText(
      find.byKey(const Key('contact-address-postal-code-0')),
      '20457',
    );
    await tester.enterText(
      find.byKey(const Key('contact-address-city-0')),
      'Hamburg',
    );
    await tester.enterText(
      find.byKey(const Key('contact-birthday')),
      '17.05.1980',
    );
    await tester.enterText(
      find.byKey(const Key('contact-notes')),
      'Kennt das Projekt seit 2024.',
    );
    await tester.tap(find.byKey(const Key('contact-save')));
    await tester.pumpAndSettle();

    expect(dataSource.savedContacts, hasLength(1));
    final saved = dataSource.savedContacts.single;
    expect(saved.name, 'Lena Fischer');
    expect(saved.company, 'Fischer GmbH');
    expect(saved.emails.single.address, 'lena@example.org');
    expect(saved.emails.single.label, ContactLabel.work);
    expect(saved.phones.single.number, '+49 40 123456');
    expect(saved.addresses.single.city, 'Hamburg');
    expect(saved.birthday, DateTime(1980, 5, 17));
    expect(saved.notes, 'Kennt das Projekt seit 2024.');
    expect(find.text('Lena Fischer'), findsNWidgets(2));
    expect(find.textContaining('20457 Hamburg'), findsOneWidget);
    expect(find.text('17.05.1980'), findsOneWidget);

    // The search narrows the list.
    await tester.enterText(find.byKey(const Key('contact-search')), 'Fischer');
    await tester.pump();
    expect(find.text('Anna Schneider'), findsNothing);
    expect(find.text('Lena Fischer'), findsNWidgets(2));

    // "E-Mail senden" opens the composer addressed to the contact.
    await tester.tap(find.byKey(const Key('contact-compose')));
    await tester.pumpAndSettle();
    expect(find.text('Lena Fischer <lena@example.org>'), findsOneWidget);
    await tester.tap(find.byKey(const Key('floating-window-close')).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('contact-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(dataSource.deletedContactIds, [saved.id]);
    expect(find.text('Lena Fischer'), findsNothing);
  });

  testWidgets('repeats an appointment and removes a single occurrence', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final dataSource = RecordingMailDataSource(configuredCalendarEvents: []);
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('module-Kalender')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('calendar-view-day')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    final today = DateTime.now();
    await tester.enterText(find.byKey(const Key('event-title')), 'Serie');
    await tester.enterText(
      find.byKey(const Key('event-start-date')),
      formatDate(today),
    );
    await tester.enterText(find.byKey(const Key('event-start-time')), '10:00');
    await tester.enterText(
      find.byKey(const Key('event-end-date')),
      formatDate(today),
    );
    await tester.enterText(find.byKey(const Key('event-end-time')), '10:30');
    await tester.tap(find.byKey(const Key('event-repeat')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Täglich').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-repeat-end')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nach Anzahl').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('event-repeat-count')), '3');
    await tester.pump();
    expect(find.text('Täglich, 3 Termine'), findsOneWidget);
    await tester.tap(find.byKey(const Key('event-save')));
    await tester.pumpAndSettle();

    final saved = dataSource.savedEvents.single;
    expect(saved.recurrence?.frequency, RecurrenceFrequency.daily);
    expect(saved.recurrence?.count, 3);
    expect(find.textContaining('Serie'), findsOneWidget);

    // The second day shows the second occurrence; removing it keeps the
    // third.
    await tester.tap(find.byKey(const Key('calendar-next')));
    await tester.pump();
    expect(find.textContaining('Serie'), findsOneWidget);
    await tester.tap(find.byKey(Key('calendar-event-${saved.id}')));
    await tester.pumpAndSettle();
    expect(_windowTitle(tester), saved.title);
    await tester.tap(find.byKey(const Key('event-delete-occurrence')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-delete-occurrence-confirm')));
    await tester.pumpAndSettle();
    final secondDay = formatIsoDate(today.add(const Duration(days: 1)));
    expect(dataSource.savedEvents.last.exceptionDates, [secondDay]);
    expect(find.textContaining('Serie'), findsNothing);
    await tester.tap(find.byKey(const Key('calendar-next')));
    await tester.pump();
    expect(find.textContaining('Serie'), findsOneWidget);
    await tester.tap(find.byKey(const Key('calendar-next')));
    await tester.pump();
    expect(
      find.textContaining('Serie'),
      findsNothing,
      reason: 'the series ends after three occurrences',
    );
  });

  testWidgets('connects a CalDAV account and switches its calendar off', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const calendar = WorkspaceCollection(
      id: 'dav.cloud.cal',
      accountId: 'dav.cloud',
      kind: CollectionKind.calendar,
      name: 'Privat',
      color: '#FF8800',
    );
    final dataSource = RecordingMailDataSource(
      configuredCollections: const [calendar],
      discoveredCollections: const [
        DiscoveredCollection(
          kind: CollectionKind.calendar,
          href: '/dav/calendars/timm/privat/',
          name: 'Privat',
        ),
        DiscoveredCollection(
          kind: CollectionKind.addressBook,
          href: '/dav/addressbooks/timm/kontakte/',
          name: 'Kontakte',
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Noch kein Kalender- oder Kontaktkonto'),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('dav-account-add')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('dav-name')), 'Nextcloud');
    await tester.enterText(
      find.byKey(const Key('dav-server')),
      'https://cloud.example.org/remote.php/dav/',
    );
    await tester.enterText(find.byKey(const Key('dav-username')), 'timm');
    await tester.enterText(find.byKey(const Key('dav-password')), 'falsch');
    await tester.tap(find.byKey(const Key('dav-test')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dav-test-error')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('dav-password')), 'geheim');
    await tester.tap(find.byKey(const Key('dav-test')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dav-test-result')), findsOneWidget);
    expect(find.text('Privat · Kalender'), findsOneWidget);
    expect(find.text('Kontakte · Adressbuch'), findsOneWidget);

    await tester.tap(find.byKey(const Key('dav-save')));
    await tester.pumpAndSettle();
    expect(dataSource.savedDavAccounts.single.displayName, 'Nextcloud');
    expect(dataSource.savedDavAccounts.single.username, 'timm');
    expect(dataSource.savedDavPasswords, ['geheim']);
    expect(dataSource.davSyncCalls, 1, reason: 'saving starts a sync');
    // Queued snack bars cover the module rail; clear them.
    ScaffoldMessenger.of(
      tester.element(find.byKey(const Key('classic-status-bar'))),
    ).clearSnackBars();
    await tester.pumpAndSettle();

    // The synchronized calendar appears in the navigation pane.
    await tester.tap(find.byKey(const Key('module-Kalender')));
    await tester.pumpAndSettle();
    expect(find.text('Privat'), findsOneWidget);
    await tester.tap(find.byKey(const Key('collection-toggle-dav.cloud.cal')));
    await tester.pumpAndSettle();
    expect(dataSource.collectionToggles, [('dav.cloud.cal', false)]);

    // A new event can be stored in the synchronized calendar.
    await tester.tap(find.byKey(const Key('ribbon-tab-Start')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('event-title')), 'Cloud');
    await tester.tap(find.byKey(const Key('event-calendar')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Privat').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event-save')));
    await tester.pumpAndSettle();
    expect(dataSource.savedEvents.single.collectionId, 'dav.cloud.cal');

    // The account can be removed again from the settings.
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();
    final accountId = dataSource.savedDavAccounts.single.id;
    await tester.tap(find.byKey(Key('dav-account-delete-$accountId')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-delete')));
    await tester.pumpAndSettle();
    expect(dataSource.deletedDavAccountIds, [accountId]);
  });

  testWidgets('announces due reminders through the system notifier', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final notifier = RecordingSystemNotifier();
    final dataSource = RecordingMailDataSource(
      configuredTasks: [
        LocalTaskItem(
          id: 'local.task.due',
          title: 'Jetzt fällig',
          reminderAt: now.subtract(const Duration(minutes: 1)),
        ),
        LocalTaskItem(
          id: 'local.task.later',
          title: 'Später fällig',
          reminderAt: now.add(const Duration(hours: 2)),
        ),
      ],
      configuredCalendarEvents: [
        LocalCalendarItem(
          id: 'local.event.weekly',
          title: 'Wöchentlich',
          startsAt: now.add(const Duration(days: 1)),
          endsAt: now.add(const Duration(days: 1, hours: 1)),
          reminderMinutesBefore: 30,
          recurrence: const Recurrence(frequency: RecurrenceFrequency.weekly),
        ),
      ],
    );
    await tester.pumpWidget(
      MaicentaApp(mailDataSource: dataSource, systemNotifier: notifier),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder-dialog')), findsOneWidget);
    expect(notifier.shown.map((item) => item.id), ['local.task.due']);
    // The later task and the next two weekly occurrences are planned ahead.
    expect(notifier.scheduled.last.map((item) => item.id).toSet(), {
      'local.task.later',
      'local.event.weekly#${formatIsoDate(now.add(const Duration(days: 1)))}',
      'local.event.weekly#${formatIsoDate(now.add(const Duration(days: 8)))}',
    });

    await tester.tap(find.byKey(const Key('reminder-dismiss-local.task.due')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminder-dialog')), findsNothing);
    expect(
      notifier.scheduled.last.map((item) => item.id),
      isNot(contains('local.task.due')),
    );
  });

  testWidgets('shows due reminders and lets the user close or postpone them', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.now();
    final dataSource = RecordingMailDataSource(
      configuredTasks: [
        LocalTaskItem(
          id: 'local.task.reminder',
          title: 'Steuerunterlagen einreichen',
          dueAt: dateOnly(now),
          reminderAt: now.subtract(const Duration(minutes: 3)),
        ),
        LocalTaskItem(
          id: 'local.task.dismissed',
          title: 'Bereits geschlossen',
          reminderAt: now.subtract(const Duration(minutes: 3)),
          reminderDismissed: true,
        ),
      ],
      configuredCalendarEvents: [
        LocalCalendarItem(
          id: 'local.event.reminder',
          title: 'Zahnarzt',
          startsAt: now.add(const Duration(minutes: 10)),
          endsAt: now.add(const Duration(minutes: 40)),
          reminderMinutesBefore: 15,
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reminder-dialog')), findsOneWidget);
    expect(find.text('2 Erinnerungen'), findsOneWidget);
    expect(find.text('Steuerunterlagen einreichen'), findsOneWidget);
    expect(find.text('Zahnarzt'), findsOneWidget);
    expect(find.text('Bereits geschlossen'), findsNothing);

    await tester.tap(
      find.byKey(const Key('reminder-snooze-local.event.reminder')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('In 10 Minuten erneut erinnern'));
    await tester.pumpAndSettle();
    expect(find.text('Zahnarzt'), findsNothing);
    expect(find.text('1 Erinnerung'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('reminder-dismiss-local.task.reminder')),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reminder-dialog')), findsNothing);
    expect(dataSource.savedTasks, hasLength(1));
    expect(dataSource.savedTasks.single.id, 'local.task.reminder');
    expect(dataSource.savedTasks.single.reminderDismissed, isTrue);
    expect(dataSource.savedEvents, isEmpty, reason: 'postponing is not saved');
  });

  testWidgets('enters manual server settings when nothing is detected', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MailAccountConfig? testedAccount;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountSetupDialog(
            onDetect: (email) async => _manualOnlyDetection(email),
            onTest: (account, password) async {
              testedAccount = account;
              expect(password, 'app-password');
            },
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('account-identity-step')), findsOneWidget);
    expect(find.byKey(const Key('account-password')), findsNothing);
    await _enterIdentity(tester, 'Arbeit', 'user@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-method-step')), findsOneWidget);
    expect(find.textContaining('kein Anbieter'), findsOneWidget);
    expect(find.byKey(const Key('account-manual-settings')), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Server').at(0),
      'imap.example.org',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Server').at(1),
      'smtp.example.org',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Passwort oder App-Passwort'),
      'app-password',
    );
    await tester.tap(find.byKey(const Key('account-test')));
    await tester.pumpAndSettle();

    expect(testedAccount?.imapHost, 'imap.example.org');
    expect(testedAccount?.imapUsername, 'user@example.org');
    expect(testedAccount?.smtpUsername, 'user@example.org');
    expect(testedAccount?.authentication, 'password');
    expect(find.text('Verbindung erfolgreich geprüft.'), findsOneWidget);
  });

  testWidgets('recommends detected IMAP servers and asks only for a password', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MailAccountConfig? testedAccount;
    String? detectedAddress;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountSetupDialog(
            onDetect: (email) async {
              detectedAddress = email;
              return _imapDetection(email);
            },
            onTest: (account, password) async {
              testedAccount = account;
              expect(password, 'app-password');
            },
          ),
        ),
      ),
    );
    await _enterIdentity(tester, 'Arbeit', 'user@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();

    expect(detectedAddress, 'user@example.org');
    expect(
      find.byKey(const Key('account-method-imapPassword')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('account-detected-servers')), findsOneWidget);
    expect(find.byKey(const Key('account-manual-settings')), findsNothing);
    expect(find.text('Empfohlen'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Passwort deines E-Mail-Postfachs'),
      'app-password',
    );
    await tester.tap(find.byKey(const Key('account-test')));
    await tester.pumpAndSettle();

    expect(testedAccount?.imapHost, 'mail.example.org');
    expect(testedAccount?.imapPort, 993);
    expect(testedAccount?.smtpHost, 'mail.example.org');
    expect(testedAccount?.smtpPort, 587);
    expect(find.text('Verbindung erfolgreich geprüft.'), findsOneWidget);
  });

  testWidgets('a Gmail address leads to Google\'s app password page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountSetupDialog(
            onDetect: (email) => MailSetupProbe(
              MockClient((_) async => http.Response('', 404)),
              discover: (_) async => const [],
              googleSignInAvailable: false,
            ).detect(email),
            onTest: (account, password) async {},
          ),
        ),
      ),
    );
    await _enterIdentity(tester, 'Privat', 'user@gmail.com');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();

    expect(find.textContaining('App-Passwort'), findsWidgets);
    expect(find.byKey(const Key('account-method-google')), findsNothing);
    expect(
      find.byKey(const Key('account-app-password-page')),
      findsOneWidget,
      reason: 'the password step links to the page that creates one',
    );
    expect(find.byKey(const Key('account-detected-servers')), findsOneWidget);
  });

  testWidgets('saves a newly detected account in one step', (tester) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AccountSetupResult? result;
    var connectionTests = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-auto-account'),
            onPressed: () async {
              result = await showDialog<AccountSetupResult>(
                context: context,
                builder: (_) => AccountSetupDialog(
                  onDetect: (email) async => _imapDetection(email),
                  onTest: (_, password) async {
                    connectionTests += 1;
                    expect(password, 'app-password');
                  },
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-auto-account')));
    await tester.pumpAndSettle();
    await _enterIdentity(tester, 'Arbeit', 'user@example.org');
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('account-sender-name')),
        matching: find.byType(TextField),
      ),
      '  Timm Beckmann ',
    );
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Passwort deines E-Mail-Postfachs'),
      'app-password',
    );
    await tester.tap(find.byKey(const Key('account-save')));
    await tester.pumpAndSettle();

    expect(connectionTests, 1);
    // The label stays in the app; recipients see the sender name.
    expect(result?.account.displayName, 'Arbeit');
    expect(result?.account.senderName, 'Timm Beckmann');
    expect(
      result?.account.senderIdentities.first.label,
      'Timm Beckmann <user@example.org>',
    );
    expect(result?.account.imapHost, 'mail.example.org');
    expect(result?.account.smtpPort, 587);
    expect(result?.account.provider, 'imap');
    expect(result?.password, 'app-password');
  });

  testWidgets('lets the user override the recommendation with manual servers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AccountSetupDialog(
            onDetect: (email) async => _imapDetection(email),
            onTest: (_, _) async {},
          ),
        ),
      ),
    );
    await _enterIdentity(tester, 'Arbeit', 'user@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-manual-settings')), findsNothing);

    await tester.tap(find.byKey(const Key('account-method-manual')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('account-manual-settings')), findsOneWidget);
    expect(find.byKey(const Key('account-imap-host')), findsOneWidget);
    // The detected servers are prefilled so the user only adjusts what differs.
    final imapHostField = tester.widget<TextField>(
      find.descendant(
        of: find.byKey(const Key('account-imap-host')),
        matching: find.byType(TextField),
      ),
    );
    expect(imapHostField.controller?.text, 'mail.example.org');

    await tester.tap(find.byKey(const Key('account-back')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-identity-step')), findsOneWidget);
  });

  testWidgets('edits an existing account without re-entering its password', (
    tester,
  ) async {
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    AccountSetupResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-existing-account'),
            onPressed: () async {
              result = await showDialog<AccountSetupResult>(
                context: context,
                builder: (_) => AccountSetupDialog(
                  existing: account,
                  onDetect: (_) async => fail('editing must not re-detect'),
                  onTest: (_, _) async {},
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-existing-account')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('account-method-step')), findsOneWidget);
    expect(find.byKey(const Key('account-back')), findsNothing);
    expect(find.byKey(const Key('account-manual-settings')), findsOneWidget);
    await tester.tap(find.byKey(const Key('account-save')));
    await tester.pumpAndSettle();

    expect(result?.account.id, 'account.work');
    expect(result?.account.imapHost, 'imap.example.org');
    expect(result?.password, isEmpty);
  });

  testWidgets('connects Exchange Online classically through OAuth and IMAP', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MailAccountConfig? testedAccount;
    MailOAuthTokens? testedTokens;
    AccountSetupResult? result;
    final tokens = MailOAuthTokens(
      provider: MailOAuthProvider.microsoft365,
      clientId: 'public-client-id',
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      expiresAt: DateTime.utc(2030),
      tokenEndpoint:
          'https://login.microsoftonline.com/common/oauth2/v2.0/token',
      scopes: 'offline_access https://outlook.office.com/SMTP.Send',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-oauth-account'),
            onPressed: () async {
              result = await showDialog<AccountSetupResult>(
                context: context,
                builder: (_) => AccountSetupDialog(
                  onDetect: (email) async => _microsoftDetection(email),
                  onTest: (_, _) async {},
                  onAuthorizeOAuth: (provider, address) async {
                    expect(provider, MailOAuthProvider.microsoft365);
                    expect(address, 'alex@example.org');
                    return tokens;
                  },
                  onTestOAuth: (account, authorizedTokens) async {
                    testedAccount = account;
                    testedTokens = authorizedTokens;
                  },
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-oauth-account')));
    await tester.pumpAndSettle();
    await _enterIdentity(tester, 'Exchange', 'alex@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Microsoft 365 registriert'), findsOneWidget);

    // The user prefers the classic protocols over the recommendation.
    await tester.tap(find.byKey(const Key('account-method-microsoftImap')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-oauth-login')));
    await tester.pumpAndSettle();

    expect(testedTokens, same(tokens));
    expect(testedAccount?.authentication, 'oauth2');
    expect(testedAccount?.provider, 'imap');
    expect(testedAccount?.oauthProvider, 'microsoft365');
    expect(testedAccount?.imapHost, 'outlook.office365.com');
    expect(testedAccount?.smtpHost, 'smtp.office365.com');
    // A successful sign-in finishes the setup without a second click.
    expect(result?.oauthTokens, same(tokens));
    expect(result?.account.oauthProvider, 'microsoft365');
    expect(find.byKey(const Key('account-method-step')), findsNothing);
  });

  testWidgets('a browser sign-in can be cancelled and started again', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var signIns = 0;
    var dialogClosed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-oauth-account'),
            onPressed: () async {
              await showDialog<AccountSetupResult>(
                context: context,
                builder: (_) => AccountSetupDialog(
                  onDetect: (email) async => _microsoftDetection(email),
                  onTest: (_, _) async {},
                  // The browser window was closed: no redirect ever arrives.
                  onAuthorizeOAuth: (provider, address) {
                    signIns++;
                    return Completer<MailOAuthTokens>().future;
                  },
                  onTestOAuth: (_, _) async {},
                ),
              );
              dialogClosed = true;
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-oauth-account')));
    await tester.pumpAndSettle();
    await _enterIdentity(tester, 'Exchange', 'alex@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('account-oauth-login')));
    await tester.pump();
    expect(signIns, 1);
    expect(find.byKey(const Key('account-oauth-login')), findsNothing);
    final back = tester.widget<TextButton>(
      find.byKey(const Key('account-back')),
    );
    expect(back.onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('account-oauth-cancel')));
    await tester.pump();
    await tester.pump();
    expect(find.text('Anmeldung abgebrochen.'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.byKey(const Key('account-oauth-login')));
    await tester.pump();
    expect(signIns, 2);
    await tester.tap(find.byKey(const Key('account-cancel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(dialogClosed, isTrue);
  });

  testWidgets('explains a sign-in that did not allow mail access', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var mailboxTested = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-oauth-account'),
            onPressed: () => showDialog<AccountSetupResult>(
              context: context,
              builder: (_) => AccountSetupDialog(
                onDetect: (email) async => _microsoftDetection(email),
                onTest: (_, _) async {},
                // The Gmail permission was left unticked on the consent page.
                onAuthorizeOAuth: (provider, address) async =>
                    throw OAuthMailAccessNotGranted(provider),
                onTestOAuth: (_, _) async => mailboxTested = true,
              ),
            ),
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-oauth-account')));
    await tester.pumpAndSettle();
    await _enterIdentity(tester, 'Exchange', 'alex@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-oauth-login')));
    await tester.pumpAndSettle();

    expect(mailboxTested, isFalse);
    expect(
      find.textContaining('keinen Zugriff auf deine E-Mails'),
      findsOneWidget,
    );
    expect(find.textContaining('fehlgeschlagen'), findsNothing);
    expect(find.byKey(const Key('account-oauth-login')), findsOneWidget);
  });

  testWidgets('recommends the Microsoft Graph API for Microsoft 365 domains', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    MailAccountConfig? testedAccount;
    AccountSetupResult? result;
    final tokens = MailOAuthTokens(
      provider: MailOAuthProvider.microsoftGraph,
      clientId: 'public-client-id',
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      expiresAt: DateTime.utc(2030),
      tokenEndpoint:
          'https://login.microsoftonline.com/common/oauth2/v2.0/token',
      scopes: 'offline_access https://graph.microsoft.com/Mail.ReadWrite',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            key: const Key('open-graph-account'),
            onPressed: () async {
              result = await showDialog<AccountSetupResult>(
                context: context,
                builder: (_) => AccountSetupDialog(
                  onDetect: (email) async => _microsoftDetection(email),
                  onTest: (_, _) async {},
                  onAuthorizeOAuth: (provider, address) async {
                    expect(provider, MailOAuthProvider.microsoftGraph);
                    return tokens;
                  },
                  onTestOAuth: (account, authorizedTokens) async {
                    testedAccount = account;
                  },
                ),
              );
            },
            child: const Text('Öffnen'),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('open-graph-account')));
    await tester.pumpAndSettle();
    await _enterIdentity(tester, 'Exchange Graph', 'alex@example.org');
    await tester.tap(find.byKey(const Key('account-continue')));
    await tester.pumpAndSettle();

    // No protocol vocabulary in the main view; the recommendation is
    // preselected and the sign-in button speaks plainly.
    expect(find.text('Mit Microsoft anmelden'), findsOneWidget);
    expect(find.byKey(const Key('account-manual-settings')), findsNothing);
    expect(find.byKey(const Key('account-password')), findsNothing);
    expect(find.text('Empfohlen'), findsOneWidget);
    // One primary action only; no duplicate "Anmelden und testen" row.
    expect(find.byKey(const Key('account-test')), findsNothing);
    expect(find.byKey(const Key('account-save')), findsNothing);

    await tester.tap(find.byKey(const Key('account-oauth-login')));
    await tester.pumpAndSettle();

    expect(testedAccount?.authentication, 'oauth2');
    expect(testedAccount?.provider, 'microsoft_graph');
    expect(testedAccount?.oauthProvider, 'microsoft_graph');
    expect(testedAccount?.imapUsername, 'alex@example.org');
    expect(result?.account.provider, 'microsoft_graph');
    expect(result?.oauthTokens, same(tokens));
  });
  testWidgets('collapses and expands nested folders and persists the state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const folders = [
      MailFolder(
        id: 'work.inbox',
        accountId: 'work',
        displayName: 'Posteingang',
        role: 'inbox',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.trade',
        accountId: 'work',
        displayName: 'Posteingang/12 Level Trade',
        role: 'custom',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.sync',
        accountId: 'work',
        displayName: 'Synchronisierungsprobleme',
        role: 'custom',
        unreadCount: 0,
        totalCount: 0,
      ),
      MailFolder(
        id: 'work.sync.conflicts',
        accountId: 'work',
        displayName: 'Synchronisierungsprobleme/Konflikte',
        role: 'custom',
        unreadCount: 0,
        totalCount: 0,
      ),
    ];
    final dataSource = RecordingMailDataSource(
      configuredFolders: folders,
      configuredFavoriteFolderIds: const [],
      configuredMessages: const [],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    // Nested folders are visible and indented below their parents.
    expect(find.byKey(const Key('folder-work.trade')), findsOneWidget);
    expect(find.byKey(const Key('folder-work.sync.conflicts')), findsOneWidget);
    expect(find.text('12 Level Trade'), findsOneWidget);
    expect(find.text('Konflikte'), findsOneWidget);
    expect(find.byKey(const Key('folder-toggle-work.inbox')), findsOneWidget);
    expect(find.byKey(const Key('folder-toggle-work.sync')), findsOneWidget);
    expect(find.byKey(const Key('folder-toggle-work.trade')), findsNothing);

    await tester.tap(find.byKey(const Key('folder-toggle-work.inbox')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('folder-work.trade')), findsNothing);
    expect(find.byKey(const Key('folder-work.sync.conflicts')), findsOneWidget);
    expect(dataSource.collapsedFolderSaves, [
      ['work.inbox'],
    ]);

    await tester.tap(find.byKey(const Key('folder-toggle-work.inbox')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('folder-work.trade')), findsOneWidget);
    expect(dataSource.collapsedFolderSaves.last, isEmpty);
  });

  testWidgets('collapses the favorites and account groups in the folder pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dataSource = RecordingMailDataSource(configuredMessages: const []);
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('folder-virtual.unread')), findsOneWidget);
    expect(find.byKey(const Key('folder-personal.inbox')), findsOneWidget);

    // Favorites: the section header toggles its whole block, including the
    // virtual folders that belong to it.
    await tester.tap(find.byKey(const Key('group-toggle-favorites')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('folder-virtual.unread')), findsNothing);
    expect(
      find.byKey(const Key('favorite-folder-personal.inbox')),
      findsNothing,
    );
    expect(find.byKey(const Key('folder-personal.inbox')), findsOneWidget);
    expect(dataSource.collapsedFolderSaves.last, ['group.favorites']);

    // Account group: hides every folder row of that account only.
    await tester.tap(find.byKey(const Key('group-toggle-personal')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('folder-personal.inbox')), findsNothing);
    expect(
      dataSource.collapsedFolderSaves.last,
      unorderedEquals(['group.favorites', 'group.personal']),
    );

    await tester.tap(find.byKey(const Key('group-toggle-favorites')));
    await tester.tap(find.byKey(const Key('group-toggle-personal')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('folder-virtual.unread')), findsOneWidget);
    expect(find.byKey(const Key('folder-personal.inbox')), findsOneWidget);
    expect(dataSource.collapsedFolderSaves.last, isEmpty);
  });

  testWidgets('shows synchronization progress in the status bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatusBar(
            module: WorkspaceModule.mail,
            itemCount: 12,
            unreadCount: 3,
            pendingMailOperations: 0,
            synchronizing: true,
            catalogMessagesRemaining: 250,
            offlineMode: false,
            zoom: 1,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('status-sync-indicator')), findsOneWidget);
    expect(
      find.textContaining('Synchronisierung läuft · noch 250 Nachrichten'),
      findsOneWidget,
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: StatusBar(
            module: WorkspaceModule.mail,
            itemCount: 12,
            unreadCount: 3,
            pendingMailOperations: 0,
            offlineMode: false,
            zoom: 1,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('status-sync-indicator')), findsNothing);
    expect(find.textContaining('Alle Ordner sind verfügbar'), findsOneWidget);
  });
  testWidgets('shows version and platform in the about dialog', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaicentaApp(
        mailDataSource: RecordingMailDataSource(configuredMessages: const []),
        loadBuildInfo: () async => const MaicentaBuildInfo(
          version: '0.1.0-beta.1',
          buildNumber: '2',
          platform: 'macOS Version 15.6',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Optionen')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('options-about')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('about-dialog')), findsOneWidget);
    expect(find.text('Version 0.1.0-beta.1 (2)'), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    expect(
      find.text('MAICENTA 0.1.0-beta.1 (2) · macOS Version 15.6'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('about-licenses')), findsOneWidget);
  });

  test('build version constant matches pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsLinesSync();
    final line = pubspec.firstWhere((line) => line.startsWith('version:'));
    final version = line.substring('version:'.length).trim().split('+').first;
    expect(maicentaVersion, version);
  });

  test('parses the generated Rust license notice into blocks', () {
    const notice = """
MAICENTA Rust third-party notices
==== LICENSE: MIT
PACKAGES: serde 1.0.0, tokio 1.47.1

Permission is hereby granted, free of charge.

==== LICENSE: Apache-2.0
PACKAGES: reqwest 0.12.0

Licensed under the Apache License, Version 2.0.
""";
    final blocks = parseRustLicenseNotice(notice);
    expect(blocks, hasLength(2));
    expect(blocks.first.packages, ['serde 1.0.0', 'tokio 1.47.1']);
    expect(blocks.first.text, startsWith('Permission is hereby granted'));
    expect(blocks.last.packages, ['reqwest 0.12.0']);
  });

  testWidgets('stores sender aliases from the account settings', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.strato',
      displayName: 'Timm Beckmann',
      senderName: 'Timm Beckmann',
      email: 'timm@example.org',
      imapHost: 'imap.strato.de',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'timm@example.org',
      smtpHost: 'smtp.strato.de',
      smtpPort: 465,
      smtpSecurity: 'tls',
      smtpUsername: 'timm@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('account-aliases-account.strato')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('alias-address-0')),
      'TIMM@example.org',
    );
    await tester.tap(find.byKey(const Key('alias-save')));
    await tester.pump();
    expect(find.byKey(const Key('alias-error')), findsOneWidget);
    expect(dataSource.savedAliases, isEmpty);

    await tester.enterText(
      find.byKey(const Key('alias-address-0')),
      'kontakt@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('alias-name-0')),
      'Example Support',
    );
    await tester.tap(find.byKey(const Key('alias-add')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const Key('alias-address-1')),
      'info@example.org',
    );
    await tester.tap(find.byKey(const Key('alias-save')));
    await tester.pumpAndSettle();

    expect(dataSource.savedAliases['account.strato'], const [
      MailSenderAlias(
        address: 'kontakt@example.org',
        displayName: 'Example Support',
      ),
      MailSenderAlias(address: 'info@example.org'),
    ]);
  });

  testWidgets('chooses how much mail an account keeps offline', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.webde',
      displayName: 'WEB.DE',
      email: 'timm@example.org',
      imapHost: 'imap.web.de',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'timm@example.org',
      smtpHost: 'smtp.web.de',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'timm@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline: 3 Monate'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account-offline-account.webde')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('offline-period-all')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('offline-attachments')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('offline-save')));
    await tester.pumpAndSettle();

    expect(dataSource.savedOfflinePolicies, [
      ('account.webde', OfflineMailPeriod.all, true),
    ]);
    // Saving starts the download right away.
    expect(dataSource.downloadOfflineCalls, 1);

    await tester.tap(find.byKey(const Key('ribbon-tab-Datei')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Kontoeinstellungen')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline: Alle'), findsOneWidget);
  });

  testWidgets('downloads offline mail until nothing is left or it stalls', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const account = MailAccountConfig(
      id: 'account.work',
      displayName: 'Arbeit',
      email: 'user@example.org',
      imapHost: 'imap.example.org',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'user@example.org',
      smtpHost: 'smtp.example.org',
      smtpPort: 587,
      smtpSecurity: 'starttls',
      smtpUsername: 'user@example.org',
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
      offlineRemaining: const [300, 200, 0],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();
    expect(dataSource.downloadOfflineCalls, 3);

    // A call that makes no progress ends the download for this pass.
    final stalled = RecordingMailDataSource(
      configuredAccounts: const [account],
      offlineRemaining: const [300, 300, 0],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: stalled));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('ribbon-tab-Senden/Empfangen')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('ribbon-action-Alle Ordner')));
    await tester.pumpAndSettle();
    expect(stalled.downloadOfflineCalls, 2);
  });

  testWidgets('sends from a selected alias and keeps it on the saved copy', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const account = MailAccountConfig(
      id: 'account.strato',
      displayName: 'Timm Beckmann',
      senderName: 'Timm Beckmann',
      email: 'timm@example.org',
      imapHost: 'imap.strato.de',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'timm@example.org',
      smtpHost: 'smtp.strato.de',
      smtpPort: 465,
      smtpSecurity: 'tls',
      smtpUsername: 'timm@example.org',
      aliases: [
        MailSenderAlias(
          address: 'kontakt@example.org',
          displayName: 'Example Support',
        ),
      ],
    );
    final dataSource = RecordingMailDataSource(
      configuredAccounts: const [account],
      configuredFolders: const [
        MailFolder(
          id: 'account.strato.inbox',
          accountId: 'account.strato',
          displayName: 'Posteingang',
          role: 'inbox',
          unreadCount: 0,
          totalCount: 0,
        ),
        MailFolder(
          id: 'account.strato.sent',
          accountId: 'account.strato',
          displayName: 'Gesendet',
          role: 'sent',
          unreadCount: 0,
          totalCount: 0,
        ),
      ],
    );
    await tester.pumpWidget(MaicentaApp(mailDataSource: dataSource));
    await tester.tap(find.byKey(const Key('new-item-button')));
    await tester.pumpAndSettle();

    expect(find.text('Timm Beckmann <timm@example.org>'), findsOneWidget);
    await tester.tap(find.byKey(const Key('compose-from')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Example Support <kontakt@example.org>').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('compose-to')),
      'anna@example.org',
    );
    await tester.enterText(
      find.byKey(const Key('compose-subject')),
      'Antwort vom Support',
    );
    await tester.tap(find.byKey(const Key('compose-send')));
    await tester.pumpAndSettle();

    expect(dataSource.sentEnvelopes, hasLength(1));
    expect(dataSource.sentEnvelopes.single.accountId, 'account.strato');
    expect(dataSource.sentEnvelopes.single.fromAddress, 'kontakt@example.org');
    expect(
      dataSource.savedMessages.single.message.email,
      'kontakt@example.org',
    );
  });

  test('replies come from the alias the original message was sent to', () {
    const account = MailAccountConfig(
      id: 'account.strato',
      displayName: 'Timm Beckmann',
      senderName: 'Timm Beckmann',
      email: 'timm@example.org',
      imapHost: 'imap.strato.de',
      imapPort: 993,
      imapSecurity: 'tls',
      imapUsername: 'timm@example.org',
      smtpHost: 'smtp.strato.de',
      smtpPort: 465,
      smtpSecurity: 'tls',
      smtpUsername: 'timm@example.org',
      aliases: [MailSenderAlias(address: 'kontakt@example.org')],
    );
    const toAlias = DemoMessage(
      id: 'm1',
      accountId: 'account.strato',
      mailboxId: 'account.strato.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Frage',
      preview: '',
      body: '',
      plainText: '',
      time: 'Jetzt',
      toRecipients: 'Example <Kontakt@Example.org>',
    );
    const toPrimary = DemoMessage(
      id: 'm2',
      accountId: 'account.strato',
      mailboxId: 'account.strato.inbox',
      sender: 'Anna',
      email: 'anna@example.org',
      subject: 'Frage',
      preview: '',
      body: '',
      plainText: '',
      time: 'Jetzt',
      toRecipients: 'timm@example.org',
    );

    expect(replySenderAddress(account, toAlias), 'kontakt@example.org');
    expect(replySenderAddress(account, toPrimary), 'timm@example.org');
    expect(replySenderAddress(null, toAlias), '');
    expect(account.senderIdentities.map((identity) => identity.label), [
      'Timm Beckmann <timm@example.org>',
      'Timm Beckmann <kontakt@example.org>',
    ]);
  });
}

Future<void> _enterIdentity(
  WidgetTester tester,
  String name,
  String address,
) async {
  await tester.enterText(
    find.descendant(
      of: find.byKey(const Key('account-display-name')),
      matching: find.byType(TextField),
    ),
    name,
  );
  await tester.enterText(
    find.widgetWithText(TextField, 'E-Mail-Adresse'),
    address,
  );
}

const _detectedServers = DiscoveredMailSettings(
  imapHost: 'mail.example.org',
  imapPort: 993,
  imapSecurity: 'tls',
  imapUsername: 'user@example.org',
  smtpHost: 'mail.example.org',
  smtpPort: 587,
  smtpSecurity: 'starttls',
  smtpUsername: 'user@example.org',
  source: 'DNS-SRV',
);

MailSetupDetection _manualOnlyDetection(String email) => MailSetupDetection(
  emailAddress: email,
  suggestions: const [
    MailSetupSuggestion(method: MailSetupMethod.manual, recommended: true),
  ],
  summary: 'Für example.org wurde kein Anbieter automatisch erkannt.',
);

MailSetupDetection _imapDetection(String email) => MailSetupDetection(
  emailAddress: email,
  suggestions: const [
    MailSetupSuggestion(
      method: MailSetupMethod.imapPassword,
      settingsCandidates: [_detectedServers],
      recommended: true,
    ),
    MailSetupSuggestion(
      method: MailSetupMethod.manual,
      settingsCandidates: [_detectedServers],
    ),
  ],
  summary: 'Servereinstellungen für example.org gefunden (DNS-SRV).',
);

MailSetupDetection _microsoftDetection(String email) => MailSetupDetection(
  emailAddress: email,
  suggestions: const [
    MailSetupSuggestion(
      method: MailSetupMethod.microsoftGraph,
      recommended: true,
    ),
    MailSetupSuggestion(method: MailSetupMethod.microsoftImap),
    MailSetupSuggestion(method: MailSetupMethod.manual),
  ],
  summary: 'Die Domain example.org ist bei Microsoft 365 registriert.',
);

class RecordingMailDataSource implements MailDataSource {
  RecordingMailDataSource({
    this.configuredAccounts = const [],
    this.configuredFolders = demoFolders,
    this.configuredFavoriteFolderIds = const [
      'personal.inbox',
      'personal.drafts',
      'personal.sent',
    ],
    this.configuredDarkModeEnabled = false,
    this.configuredPaneWidths,
    this.configuredSpaces = const [],
    this.configuredActiveSpaceId,
    this.configuredFolderOrderIds = const [],
    this.configuredAccountOrderIds = const [],
    this.failAccountOrder = false,
    this.synchronizeGate,
    this.configuredMessages = demoMessages,
    this.configuredSearchResults,
    this.loadedMessage,
    this.messageRemovedOnLoad = false,
    this.automaticSynchronization = false,
    this.idleOutcomes = const [],
    this.configuredMailboxPage = const [],
    this.syncCatalogRemaining = const [],
    this.syncDeltaMailboxes = 0,
    this.syncFullMailboxes = 0,
    this.syncQresyncMailboxes = 0,
    this.offlineRemaining = const [],
    this.syncWarnings = const [],
    this.syncMailboxesRemaining = const [],
    this.pendingOperations = 0,
    this.draftSyncOutcome = const DraftSyncOutcome(synchronized: 1, pending: 0),
    List<LocalCalendarItem>? configuredCalendarEvents,
    List<LocalTaskItem>? configuredTasks,
    List<LocalContactItem>? configuredContacts,
    this.configuredDavAccounts = const [],
    this.configuredCollections = const [],
    this.discoveredCollections = const [],
  }) : configuredCalendarEvents =
           configuredCalendarEvents ?? demoCalendarEvents,
       configuredTasks = configuredTasks ?? demoTasks,
       configuredContacts = configuredContacts ?? demoContacts;

  final List<LocalCalendarItem> configuredCalendarEvents;
  final List<LocalTaskItem> configuredTasks;
  final List<LocalContactItem> configuredContacts;
  final List<DavAccountConfig> configuredDavAccounts;
  final List<WorkspaceCollection> configuredCollections;

  /// Warnings every mail synchronization reports.
  final List<String> syncWarnings;

  /// Mailboxes each successive synchronization pass leaves out.
  final List<int> syncMailboxesRemaining;

  /// What a DAV connection test reports.
  final List<DiscoveredCollection> discoveredCollections;
  final List<DavAccountConfig> savedDavAccounts = [];
  final List<String> savedDavPasswords = [];
  final List<String> deletedDavAccountIds = [];
  final List<(String, bool)> collectionToggles = [];
  int davSyncCalls = 0;

  final List<MailAccountConfig> configuredAccounts;
  final List<MailFolder> configuredFolders;
  final List<String> configuredFavoriteFolderIds;
  final bool configuredDarkModeEnabled;
  final MailPaneWidths? configuredPaneWidths;
  final List<WorkspaceSpace> configuredSpaces;
  final String? configuredActiveSpaceId;
  final spaceSaves = <List<WorkspaceSpace>>[];
  final activeSpaceSaves = <String?>[];
  final List<String> configuredFolderOrderIds;
  final List<String> configuredAccountOrderIds;
  final bool failAccountOrder;

  /// Holds every synchronization pass until completed, simulating a long
  /// running server exchange.
  final Completer<void>? synchronizeGate;
  final List<DemoMessage> configuredMessages;
  final List<DemoMessage>? configuredSearchResults;
  final DemoMessage? loadedMessage;
  final bool messageRemovedOnLoad;
  final bool automaticSynchronization;
  final List<MailboxIdleOutcome> idleOutcomes;
  final List<DemoMessage> configuredMailboxPage;
  final List<int> syncCatalogRemaining;
  final int syncDeltaMailboxes;
  final int syncFullMailboxes;
  final int syncQresyncMailboxes;

  /// What each offline download call reports as still to do.
  final List<int> offlineRemaining;
  int downloadOfflineCalls = 0;
  final List<(String, OfflineMailPeriod, bool)> savedOfflinePolicies = [];
  final DraftSyncOutcome draftSyncOutcome;
  int pendingOperations;
  int synchronizeCalls = 0;
  int synchronizationStopRequests = 0;
  int synchronizationStopResets = 0;

  @override
  void requestSynchronizationStop() => synchronizationStopRequests += 1;

  @override
  void resetSynchronizationStop() => synchronizationStopResets += 1;
  int waitForMailboxChangeCalls = 0;
  int draftSynchronizeCalls = 0;
  final List<String> draftSynchronizedAccountIds = [];
  int searchCalls = 0;
  bool lastSearchIncludedContent = false;
  bool lastSearchNewestFirst = false;
  String? lastSearchQuery;

  /// Results of the profile search once a server search downloaded mail.
  List<DemoMessage>? searchResultsAfterServerSearch;

  /// What each server search reports; it waits for [serverSearchGate].
  ServerSearchOutcome serverSearchOutcome = ServerSearchOutcome.none;
  Completer<void>? serverSearchGate;
  final List<String> serverSearchQueries = [];
  final List<Set<String>?> serverSearchScopes = [];
  int serverSearchCancels = 0;
  bool serverSearchDownloaded = false;
  int loadMessageContentCalls = 0;

  /// What preparing a server draft for editing returns or throws.
  DemoMessage? preparedDraft;
  Object? prepareDraftError;
  int prepareDraftCalls = 0;

  /// Holds back loaded message content until completed, when set.
  Completer<void>? loadMessageContentGate;
  int loadMailboxPageCalls = 0;
  final List<int> loadMailboxOffsets = [];
  final largestRequests = <(String, String?, int)>[];
  final emptiedFolders = <String>[];
  final paneWidthSaves = <MailPaneWidths>[];
  final permanentlyDeleted = <String>[];
  final List<DemoMessage> updatedMessages = [];
  final List<List<String>> favoriteFolderSaves = [];
  final List<bool> darkModeSaves = [];
  final List<
    ({
      DemoMessage message,
      String plainText,
      String htmlText,
      List<String> attachmentPaths,
      List<String> retainedAttachmentIds,
      String draftTo,
      String draftCc,
      String draftBcc,
      String editorDeltaJson,
      bool draft,
    })
  >
  savedMessages = [];
  final List<({String attachmentId, String destinationPath})>
  exportedAttachments = [];
  final List<LocalTaskItem> savedTasks = [];
  final List<LocalCalendarItem> savedEvents = [];
  final List<LocalContactItem> savedContacts = [];
  final List<String> deletedEventIds = [];
  final List<String> deletedTaskIds = [];
  final List<String> deletedContactIds = [];
  final List<String> deletedAccountIds = [];
  final Map<String, List<MailSenderAlias>> savedAliases = {};
  final List<
    ({
      String accountId,
      String? fromAddress,
      List<String> to,
      List<String> cc,
      List<String> bcc,
      String subject,
      String htmlText,
      List<String> attachmentPaths,
      List<String> storedAttachmentIds,
      bool highImportance,
    })
  >
  sentEnvelopes = [];
  final List<MailAnswer?> sentAnswers = [];
  final List<SentMail?> savedSentAs = [];
  final List<List<ComposeInlineImage>> sentInlineImages = [];
  final List<List<ComposeInlineImage>> savedInlineImages = [];
  final Map<String, List<DemoMessage>> conversations = {};
  final List<String> conversationRequests = [];
  final List<List<String>?> conversationScopes = [];
  Completer<void>? unscopedConversationGate;
  String? sentCopyNotice;
  Set<String>? lastSearchMailboxIds;

  @override
  List<MailFolder> get folders => configuredFolders;

  @override
  List<String> get favoriteFolderIds => configuredFavoriteFolderIds;

  @override
  List<String> get collapsedFolderIds => const [];

  @override
  List<String> get folderOrderIds => configuredFolderOrderIds;

  @override
  List<String> get accountOrderIds => configuredAccountOrderIds;

  final accountOrderSaves = <List<String>>[];

  @override
  Future<void> saveAccountOrder(List<String> accountIds) async {
    accountOrderSaves.add(List<String>.of(accountIds));
    if (failAccountOrder) throw StateError('disk full');
  }

  final collapsedFolderSaves = <List<String>>[];
  final folderOrderSaves = <List<String>>[];

  @override
  bool get darkModeEnabled => configuredDarkModeEnabled;

  @override
  List<WorkspaceSpace> get spaces => configuredSpaces;

  @override
  String? get activeSpaceId => configuredActiveSpaceId;

  @override
  List<DemoMessage> get messages => configuredMessages;

  @override
  List<LocalCalendarItem> get calendarEvents => configuredCalendarEvents;

  @override
  List<LocalTaskItem> get tasks => configuredTasks;

  @override
  List<LocalContactItem> get contacts => configuredContacts;

  @override
  List<MailAccountConfig> get mailAccounts => [
    for (final account in configuredAccounts) withSavedOfflinePolicy(account),
  ];

  MailAccountConfig withSavedOfflinePolicy(MailAccountConfig account) {
    for (final (id, period, attachments) in savedOfflinePolicies.reversed) {
      if (id == account.id) {
        return account.copyWith(
          offlinePeriod: period,
          offlineAttachments: attachments,
        );
      }
    }
    return account;
  }

  @override
  List<DavAccountConfig> get davAccounts => configuredDavAccounts;

  @override
  List<WorkspaceCollection> get collections => configuredCollections;

  @override
  int get pendingMailOperations => pendingOperations;

  @override
  bool get isPersistent => true;

  @override
  bool get automaticSynchronizationEnabled => automaticSynchronization;

  @override
  Future<MailboxIdleOutcome> waitForMailboxChange(
    String mailboxId, {
    Duration timeout = const Duration(seconds: 110),
  }) async {
    final index = waitForMailboxChangeCalls++;
    return index < idleOutcomes.length
        ? idleOutcomes[index]
        : const MailboxIdleOutcome(idleSupported: false, changed: false);
  }

  @override
  Future<DemoMessage> saveMessage(
    DemoMessage message, {
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> retainedAttachmentIds,
    required String draftTo,
    required String draftCc,
    required String draftBcc,
    required String editorDeltaJson,
    required bool draft,
    SentMail? sentAs,
    List<ComposeInlineImage> inlineImages = const [],
  }) async {
    savedSentAs.add(sentAs);
    savedInlineImages.add(inlineImages);
    savedMessages.add((
      message: message,
      plainText: plainText,
      htmlText: htmlText,
      attachmentPaths: attachmentPaths,
      retainedAttachmentIds: retainedAttachmentIds,
      draftTo: draftTo,
      draftCc: draftCc,
      draftBcc: draftBcc,
      editorDeltaJson: editorDeltaJson,
      draft: draft,
    ));
    return message;
  }

  @override
  Future<void> exportAttachment(
    String attachmentId,
    String destinationPath,
  ) async {
    exportedAttachments.add((
      attachmentId: attachmentId,
      destinationPath: destinationPath,
    ));
  }

  @override
  Future<void> exportProfile(String destinationPath, String password) async {}

  @override
  Future<WorkspaceDataSnapshot> importProfile(
    String sourcePath,
    String password,
  ) async {
    return WorkspaceDataSnapshot(
      folders: folders,
      favoriteFolderIds: favoriteFolderIds,
      darkModeEnabled: darkModeEnabled,
      messages: messages,
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts,
      pendingMailOperations: pendingOperations,
    );
  }

  @override
  Future<List<DemoMessage>> searchMessages(
    String query, {
    bool includeContent = false,
    bool newestFirst = false,
    Set<String>? mailboxIds,
  }) async {
    searchCalls += 1;
    lastSearchMailboxIds = mailboxIds;
    lastSearchIncludedContent = includeContent;
    lastSearchNewestFirst = newestFirst;
    lastSearchQuery = query;
    final afterServerSearch = searchResultsAfterServerSearch;
    if (serverSearchDownloaded && afterServerSearch != null) {
      return afterServerSearch;
    }
    final configured = configuredSearchResults;
    if (configured != null) return configured;
    final normalized = query.toLowerCase();
    return messages
        .where(
          (message) =>
              message.sender.toLowerCase().contains(normalized) ||
              message.email.toLowerCase().contains(normalized) ||
              message.subject.toLowerCase().contains(normalized) ||
              message.draftTo.toLowerCase().contains(normalized) ||
              message.draftCc.toLowerCase().contains(normalized) ||
              message.draftBcc.toLowerCase().contains(normalized) ||
              includeContent &&
                  (message.preview.toLowerCase().contains(normalized) ||
                      message.plainText.toLowerCase().contains(normalized) ||
                      message.attachments.any(
                        (attachment) => attachment.fileName
                            .toLowerCase()
                            .contains(normalized),
                      )),
        )
        .toList(growable: false);
  }

  @override
  Future<ServerSearchOutcome> searchServerMessages(
    String query, {
    Set<String>? mailboxIds,
  }) async {
    serverSearchQueries.add(query);
    serverSearchScopes.add(mailboxIds == null ? null : Set.of(mailboxIds));
    await serverSearchGate?.future;
    if (serverSearchOutcome.downloaded > 0) serverSearchDownloaded = true;
    return serverSearchOutcome;
  }

  @override
  Future<void> cancelServerSearch() async => serverSearchCancels += 1;

  @override
  Future<DemoMessage?> loadMessageContent(DemoMessage message) async {
    loadMessageContentCalls += 1;
    await loadMessageContentGate?.future;
    if (messageRemovedOnLoad) return null;
    return loadedMessage ?? message;
  }

  @override
  Future<DemoMessage?> prepareDraftForEditing(DemoMessage message) async {
    prepareDraftCalls += 1;
    final error = prepareDraftError;
    if (error != null) throw error;
    return preparedDraft ?? message.copyWith(editableDraft: true);
  }

  @override
  Future<List<DemoMessage>> loadMailboxMessages(
    String mailboxId, {
    required int offset,
    int limit = 100,
  }) async {
    loadMailboxPageCalls += 1;
    loadMailboxOffsets.add(offset);
    return configuredMailboxPage
        .where((message) => message.mailboxId == mailboxId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DemoMessage>> loadLargestMessages(
    String accountId, {
    String? mailboxId,
    required int offset,
    int limit = 100,
  }) async {
    largestRequests.add((accountId, mailboxId, offset));
    final matching =
        configuredMailboxPage
            .where(
              (message) =>
                  message.accountId == accountId &&
                  (mailboxId == null || message.mailboxId == mailboxId),
            )
            .toList()
          ..sort(compareBySize);
    return matching.skip(offset).take(limit).toList(growable: false);
  }

  @override
  Future<int> updateMessage(DemoMessage message) async {
    updatedMessages.add(message);
    return pendingOperations;
  }

  @override
  Future<void> createFolder(MailFolder folder) async {}

  @override
  Future<void> renameFolder(MailFolder folder) async {}

  @override
  Future<void> deleteFolder(String folderId, String fallbackFolderId) async {}

  @override
  Future<EmptiedFolder> deleteMessagesPermanently(
    List<String> messageIds,
  ) async {
    permanentlyDeleted.addAll(messageIds);
    return EmptiedFolder(removed: messageIds.length, kept: 0);
  }

  @override
  Future<EmptiedFolder> emptyFolder(String folderId) async {
    emptiedFolders.add(folderId);
    return EmptiedFolder(
      removed: configuredMessages
          .where((message) => message.mailboxId == folderId)
          .length,
      kept: 0,
    );
  }

  @override
  Future<void> saveFavoriteFolders(List<String> folderIds) async {
    favoriteFolderSaves.add(List<String>.of(folderIds));
  }

  @override
  Future<void> saveCollapsedFolders(List<String> folderIds) async {
    collapsedFolderSaves.add(List<String>.of(folderIds));
  }

  @override
  Future<void> saveFolderOrder(List<String> folderIds) async {
    folderOrderSaves.add(List<String>.of(folderIds));
  }

  @override
  Future<void> saveDarkMode(bool enabled) async {
    darkModeSaves.add(enabled);
  }

  @override
  MailPaneWidths? get paneWidths => configuredPaneWidths;

  @override
  Future<void> savePaneWidths(MailPaneWidths widths) async {
    paneWidthSaves.add(widths);
  }

  @override
  Future<void> saveSpaces(List<WorkspaceSpace> spaces) async {
    spaceSaves.add(List<WorkspaceSpace>.of(spaces));
  }

  List<MailRule> storedRules = [];
  final ruleRuns = <(String, List<String>, bool)>[];
  MailRuleRunResult ruleRunResult = const MailRuleRunResult();

  /// Addresses mail went to, as the composer suggests them.
  List<RecipientSuggestion> storedRecipientSuggestions = [];
  final List<List<RecipientSuggestion>> recipientSuggestionSaves = [];

  @override
  Future<List<RecipientSuggestion>> loadRecipientSuggestions() async => [
    ...storedRecipientSuggestions,
  ];

  @override
  Future<void> saveRecipientSuggestions(
    List<RecipientSuggestion> suggestions,
  ) async {
    storedRecipientSuggestions = [...suggestions];
    recipientSuggestionSaves.add([...suggestions]);
  }

  @override
  Future<List<MailRule>> loadMailRules() async => [...storedRules];

  @override
  Future<void> saveMailRules(List<MailRule> rules) async {
    storedRules = [...rules];
  }

  @override
  Future<MailRuleRunResult> runMailRulesNow(
    String mailboxId,
    List<String> ruleIds, {
    required bool dryRun,
  }) async {
    ruleRuns.add((mailboxId, ruleIds, dryRun));
    return ruleRunResult;
  }

  @override
  Future<void> saveActiveSpace(String? spaceId) async {
    activeSpaceSaves.add(spaceId);
  }

  @override
  Future<void> saveCalendarEvent(LocalCalendarItem event) async {
    savedEvents.add(event);
  }

  @override
  Future<void> deleteCalendarEvent(String eventId) async {
    deletedEventIds.add(eventId);
  }

  @override
  Future<void> saveTask(LocalTaskItem task) async {
    savedTasks.add(task);
  }

  @override
  Future<void> deleteTask(String taskId) async {
    deletedTaskIds.add(taskId);
  }

  @override
  Future<void> saveContact(LocalContactItem contact) async {
    savedContacts.add(contact);
  }

  @override
  Future<void> deleteContact(String contactId) async {
    deletedContactIds.add(contactId);
  }

  @override
  Future<List<DiscoveredCollection>> testDavAccount(
    DavAccountConfig account,
    String password,
  ) async {
    if (password == 'falsch') {
      throw Exception('the server rejected the credentials');
    }
    return discoveredCollections;
  }

  @override
  Future<void> saveDavAccount(DavAccountConfig account, String password) async {
    savedDavAccounts.add(account);
    savedDavPasswords.add(password);
  }

  @override
  Future<void> deleteDavAccount(String accountId) async {
    deletedDavAccountIds.add(accountId);
  }

  @override
  Future<void> saveCollectionEnabled(String collectionId, bool enabled) async {
    collectionToggles.add((collectionId, enabled));
  }

  @override
  Future<DavSyncOutcome> synchronizeDavAccounts() async {
    davSyncCalls += 1;
    return DavSyncOutcome(
      uploaded: 1,
      downloaded: 2,
      removed: 0,
      snapshot: WorkspaceDataSnapshot(
        folders: folders,
        favoriteFolderIds: favoriteFolderIds,
        messages: messages,
        calendarEvents: calendarEvents,
        tasks: tasks,
        contacts: contacts,
        mailAccounts: mailAccounts,
        davAccounts: [...configuredDavAccounts, ...savedDavAccounts],
        collections: configuredCollections,
        pendingMailOperations: pendingOperations,
      ),
    );
  }

  @override
  Future<void> testAccount(MailAccountConfig account, String password) async {}

  @override
  Future<void> saveAccount(MailAccountConfig account, String password) async {}

  @override
  Future<void> testOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) async {}

  @override
  Future<void> saveOAuthAccount(
    MailAccountConfig account,
    MailOAuthTokens tokens,
  ) async {}

  @override
  Future<List<MailSenderAlias>> saveAccountAliases(
    String accountId,
    List<MailSenderAlias> aliases,
  ) async {
    savedAliases[accountId] = List.of(aliases);
    return List.unmodifiable(aliases);
  }

  @override
  Future<WorkspaceDataSnapshot> deleteAccount(String accountId) async {
    deletedAccountIds.add(accountId);
    return WorkspaceDataSnapshot(
      folders: folders
          .where((folder) => folder.accountId != accountId)
          .toList(growable: false),
      favoriteFolderIds: favoriteFolderIds
          .where(
            (folderId) => folders.any(
              (folder) =>
                  folder.id == folderId && folder.accountId != accountId,
            ),
          )
          .toList(growable: false),
      darkModeEnabled: darkModeEnabled,
      messages: messages
          .where((message) => message.accountId != accountId)
          .toList(growable: false),
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts
          .where((account) => account.id != accountId)
          .toList(growable: false),
      pendingMailOperations: pendingOperations,
      syncWarnings: const [],
    );
  }

  int reloadCalls = 0;

  /// What [reloadWorkspace] finds, when set: mail changed outside the
  /// window.
  List<DemoMessage>? reloadedMessages;

  @override
  Future<WorkspaceDataSnapshot> reloadWorkspace() async {
    reloadCalls += 1;
    return WorkspaceDataSnapshot(
      folders: folders,
      favoriteFolderIds: favoriteFolderIds,
      darkModeEnabled: darkModeEnabled,
      messages: reloadedMessages ?? messages,
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts,
      pendingMailOperations: pendingOperations,
      syncWarnings: const [],
    );
  }

  /// Accounts whose inbox was checked, and what the checks find.
  final List<String> newMailChecks = [];
  Future<NewMailOutcome> Function(String accountId)? onCheckNewMail;

  @override
  Future<NewMailOutcome> checkNewMail(String accountId) async {
    newMailChecks.add(accountId);
    return await onCheckNewMail?.call(accountId) ?? const NewMailOutcome();
  }

  @override
  Future<WorkspaceDataSnapshot> synchronizeAccounts() async {
    synchronizeCalls += 1;
    if (synchronizeGate != null) await synchronizeGate!.future;
    final remainingIndex = synchronizeCalls - 1;
    return WorkspaceDataSnapshot(
      folders: folders,
      favoriteFolderIds: favoriteFolderIds,
      darkModeEnabled: darkModeEnabled,
      messages: messages,
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts,
      pendingMailOperations: pendingOperations,
      syncWarnings: syncWarnings,
      catalogMessagesRemaining: remainingIndex < syncCatalogRemaining.length
          ? syncCatalogRemaining[remainingIndex]
          : 0,
      mailboxesRemaining: remainingIndex < syncMailboxesRemaining.length
          ? syncMailboxesRemaining[remainingIndex]
          : 0,
      deltaMailboxesSynchronized: syncDeltaMailboxes,
      fullMailboxesReconciled: syncFullMailboxes,
      qresyncMailboxesSynchronized: syncQresyncMailboxes,
    );
  }

  @override
  Future<void> saveOfflineMailPolicy(
    String accountId,
    OfflineMailPeriod period, {
    required bool attachments,
  }) async {
    savedOfflinePolicies.add((accountId, period, attachments));
  }

  @override
  Future<WorkspaceDataSnapshot> downloadOfflineMail() async {
    downloadOfflineCalls += 1;
    final index = downloadOfflineCalls - 1;
    return WorkspaceDataSnapshot(
      folders: folders,
      favoriteFolderIds: favoriteFolderIds,
      darkModeEnabled: darkModeEnabled,
      messages: messages,
      calendarEvents: calendarEvents,
      tasks: tasks,
      contacts: contacts,
      mailAccounts: mailAccounts,
      davAccounts: [...configuredDavAccounts, ...savedDavAccounts],
      collections: configuredCollections,
      pendingMailOperations: pendingOperations,
      offlineItemsRemaining: index < offlineRemaining.length
          ? offlineRemaining[index]
          : 0,
    );
  }

  @override
  Future<DraftSyncOutcome> synchronizeDrafts(String accountId) async {
    draftSynchronizeCalls += 1;
    draftSynchronizedAccountIds.add(accountId);
    pendingOperations = draftSyncOutcome.pending;
    return draftSyncOutcome;
  }

  @override
  Future<List<DemoMessage>> loadConversation(
    String messageId, {
    List<String>? accountIds,
  }) async {
    conversationRequests.add(messageId);
    conversationScopes.add(accountIds);
    final gate = accountIds == null ? unscopedConversationGate : null;
    if (gate != null) await gate.future;
    final loaded = conversations[messageId] ?? const <DemoMessage>[];
    return accountIds == null
        ? loaded
        : loaded
              .where((message) => accountIds.contains(message.accountId))
              .toList();
  }

  @override
  Future<SentMail> sendAccountMessage({
    required String accountId,
    String? fromAddress,
    required List<String> to,
    required List<String> cc,
    required List<String> bcc,
    required String subject,
    required String plainText,
    required String htmlText,
    required List<String> attachmentPaths,
    required List<String> storedAttachmentIds,
    required bool highImportance,
    MailAnswer? answers,
    List<ComposeInlineImage> inlineImages = const [],
  }) async {
    sentAnswers.add(answers);
    sentInlineImages.add(inlineImages);
    sentEnvelopes.add((
      accountId: accountId,
      fromAddress: fromAddress,
      to: to,
      cc: cc,
      bcc: bcc,
      subject: subject,
      htmlText: htmlText,
      attachmentPaths: attachmentPaths,
      storedAttachmentIds: storedAttachmentIds,
      highImportance: highImportance,
    ));
    return SentMail(
      internetMessageId: '<sent.${sentEnvelopes.length}@example.org>',
      notice: sentCopyNotice,
    );
  }
}

/// Records system notifications instead of showing them.
class RecordingSystemNotifier implements SystemNotifier {
  final List<PlannedNotification> shown = [];
  final List<List<PlannedNotification>> scheduled = [];

  @override
  bool get supported => true;

  @override
  Future<void> show(PlannedNotification notification) async {
    shown.add(notification);
  }

  @override
  Future<void> schedule(List<PlannedNotification> notifications) async {
    scheduled.add(notifications);
  }
}

/// An IMAP account that has never been synchronized.
const _workAccount = MailAccountConfig(
  id: 'account.work',
  displayName: 'Arbeit',
  email: 'user@example.org',
  imapHost: 'imap.example.org',
  imapPort: 993,
  imapSecurity: 'tls',
  imapUsername: 'user@example.org',
  smtpHost: 'smtp.example.org',
  smtpPort: 587,
  smtpSecurity: 'starttls',
  smtpUsername: 'user@example.org',
);

/// The title of the floating window in front.
String? _windowTitle(WidgetTester tester) => tester
    .widgetList<Text>(find.byKey(const Key('floating-window-title-text')))
    .last
    .data;
