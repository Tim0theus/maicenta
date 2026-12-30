import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import 'content_loads.dart';
import 'mail_data.dart';
import 'mail_links.dart';
import 'mail_text_links.dart';
import 'mailbox_labels.dart';
import 'message_attachments.dart';
import 'safe_message_html.dart';
import '../workspace/floating_windows.dart';
import '../workspace/motion.dart';

const _outlookBlue = Color(0xFF0F6CBD);

Future<void> showMessageWindow(
  BuildContext context, {
  required DemoMessage message,
  required List<MailFolder> folders,
  required Future<void> Function(DemoMessage message) onReply,
  required Future<void> Function(DemoMessage message) onReplyAll,
  required Future<void> Function(DemoMessage message) onForward,
  required Future<void> Function(DemoMessage message) onEditDraft,
  required Future<DemoMessage?> Function(DemoMessage message) onUpdate,
  required Future<bool> Function(DemoMessage message, String mailboxId) onMove,
  required Future<void> Function(MailAttachmentData attachment)
  onSaveAttachment,
  required Future<DemoMessage?> Function(DemoMessage message) onReloadContent,
  Future<DemoMessage?> Function(DemoMessage message)? onLoadMissingContent,
  Future<void> Function(MailAttachmentData attachment)? onOpenAttachment,
  MailLinkActions? linkActions,
}) {
  Widget window(BuildContext _) => _MessageWindow(
    message: message,
    folders: folders,
    onReply: onReply,
    onReplyAll: onReplyAll,
    onForward: onForward,
    onEditDraft: onEditDraft,
    onUpdate: onUpdate,
    onMove: onMove,
    onSaveAttachment: onSaveAttachment,
    onOpenAttachment: onOpenAttachment,
    onReloadContent: onReloadContent,
    onLoadMissingContent: onLoadMissingContent,
    linkActions: linkActions,
  );
  return showFloatingWindow<void>(
    context,
    id: 'mail:${message.id}',
    title: message.subject.isEmpty
        ? context.l10n.messageWindowNoSubject
        : message.subject,
    icon: Icons.mail_outline,
    size: const Size(1000, 780),
    builder: window,
    fallback: () => showMaicentaDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) =>
          Dialog.fullscreen(child: window(dialogContext)),
    ),
  );
}

class _MessageWindow extends StatefulWidget {
  const _MessageWindow({
    required this.message,
    required this.folders,
    required this.onReply,
    required this.onReplyAll,
    required this.onForward,
    required this.onEditDraft,
    required this.onUpdate,
    required this.onMove,
    required this.onSaveAttachment,
    required this.onReloadContent,
    this.onLoadMissingContent,
    this.onOpenAttachment,
    this.linkActions,
  });

  final DemoMessage message;
  final List<MailFolder> folders;
  final Future<void> Function(DemoMessage message) onReply;
  final Future<void> Function(DemoMessage message) onReplyAll;
  final Future<void> Function(DemoMessage message) onForward;
  final Future<void> Function(DemoMessage message) onEditDraft;
  final Future<DemoMessage?> Function(DemoMessage message) onUpdate;
  final Future<bool> Function(DemoMessage message, String mailboxId) onMove;
  final Future<void> Function(MailAttachmentData attachment) onSaveAttachment;
  final Future<DemoMessage?> Function(DemoMessage message) onReloadContent;

  /// Fetches the text of a mail opened without any, unless that was tried
  /// before; `null` when nothing was loaded.
  final Future<DemoMessage?> Function(DemoMessage message)?
  onLoadMissingContent;
  final MailLinkActions? linkActions;
  final Future<void> Function(MailAttachmentData attachment)? onOpenAttachment;

  @override
  State<_MessageWindow> createState() => _MessageWindowState();
}

class _MessageWindowState extends State<_MessageWindow> {
  late DemoMessage message;
  String selectedTab = 'Nachricht';
  double zoom = 1;
  bool showDetails = true;
  bool busy = false;
  bool externalImagesAllowed = false;

  /// Whether the text of the mail is being fetched from the server.
  bool loadingContent = false;

  /// The user's light or dark background choice for this message.
  bool? lightBodyChoice;

  /// The target of the link under the mouse.
  final hoveredLink = HoveredLink();

  @override
  void initState() {
    super.initState();
    message = widget.message;
    // A mail without cached text fetches it right away instead of waiting
    // for "Reload content".
    final loadMissing = widget.onLoadMissingContent;
    if (loadMissing != null &&
        !message.draft &&
        !message.contentComplete &&
        !hasBlockedRemoteImages(message.body) &&
        !hasDisplayableMessageText(message.body, message.plainText)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(loadMissingContent(loadMissing));
      });
    }
  }

  Future<void> loadMissingContent(
    Future<DemoMessage?> Function(DemoMessage message) load,
  ) async {
    setState(() => loadingContent = true);
    try {
      final loaded = await load(message);
      if (mounted && loaded != null) setState(() => message = loaded);
    } finally {
      if (mounted) setState(() => loadingContent = false);
    }
  }

  @override
  void dispose() {
    hoveredLink.dispose();
    super.dispose();
  }

  Future<void> updateMessage(DemoMessage updated) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final saved = await widget.onUpdate(updated);
      if (mounted && saved != null) setState(() => message = saved);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> moveTo(String mailboxId, {bool close = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final moved = await widget.onMove(message, mailboxId);
      if (!mounted || !moved) return;
      if (close) {
        closeFloatingWindow<void>(context);
      } else {
        setState(() => message = message.copyWith(mailboxId: mailboxId));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> showExternalContent() async {
    if (hasBlockedRemoteImages(message.body)) {
      setState(() => externalImagesAllowed = true);
      return;
    }
    if (busy) return;
    // Only a reload for images can come back without any to show; a reload
    // for missing text shows its result in the window.
    final forImages = hasUnresolvedMessageImages(message.body);
    setState(() {
      busy = true;
      loadingContent = true;
    });
    try {
      final refreshed = await widget.onReloadContent(message);
      if (!mounted || refreshed == null) return;
      setState(() {
        message = refreshed;
        externalImagesAllowed = hasBlockedRemoteImages(refreshed.body);
      });
      if (forImages && !externalImagesAllowed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.messageWindowNoDisplayableExternalImages,
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
          loadingContent = false;
        });
      }
    }
  }

  MailFolder? folderForRole(String role) {
    for (final folder in widget.folders) {
      if (folder.accountId == message.accountId && folder.role == role) {
        return folder;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MaicentaPalette.of(context).window,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A floating window has its own title bar.
          if (FloatingWindowScope.maybeOf(context) == null) _titleBar(),
          _tabs(),
          _ribbon(),
          if (busy) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _content()),
          _statusBar(),
        ],
      ),
    );
  }

  Widget _titleBar() {
    return Container(
      key: const Key('classic-message-title-bar'),
      height: 39,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      padding: const EdgeInsets.only(left: 8),
      child: Row(
        children: [
          const Icon(Icons.mail_outline, size: 18, color: _outlookBlue),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              context.l10n.messageWindowTitle(
                message.subject.isEmpty
                    ? context.l10n.messageWindowNoSubject
                    : message.subject,
              ),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
          IconButton(
            key: const Key('message-window-close'),
            tooltip: context.l10n.messageWindowClose,
            onPressed: () => closeFloatingWindow<void>(context),
            icon: const Icon(Icons.close, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    const tabs = ['Datei', 'Nachricht', 'Ansicht'];
    return Container(
      key: const Key('classic-message-tabs'),
      height: 31,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            InkWell(
              key: Key('message-tab-$tab'),
              onTap: () => setState(() => selectedTab = tab),
              child: Container(
                width: tab == 'Nachricht' ? 88 : 67,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selectedTab == tab
                      ? MaicentaPalette.of(context).subtle
                      : MaicentaPalette.of(context).window,
                  border: Border(
                    bottom: BorderSide(
                      color: selectedTab == tab
                          ? _outlookBlue
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  _tabLabel(tab),
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Tabs are identified by their German names, which also form their keys.
  String _tabLabel(String tab) => switch (tab) {
    'Datei' => context.l10n.messageWindowTabFile,
    'Ansicht' => context.l10n.messageWindowTabView,
    _ => context.l10n.messageWindowTabMessage,
  };

  Widget _ribbon() {
    final l10n = context.l10n;
    final groups = switch (selectedTab) {
      'Datei' => [
        _MessageRibbonGroup(
          label: l10n.messageWindowGroupWindow,
          children: [
            _command(
              key: 'message-file-close',
              icon: Icons.close,
              label: l10n.messageWindowClose,
              onTap: () => closeFloatingWindow<void>(context),
            ),
          ],
        ),
        if (message.attachments.isNotEmpty)
          _MessageRibbonGroup(
            label: l10n.messageWindowGroupAttachments,
            children: [
              _command(
                key: 'message-save-all-attachments',
                icon: Icons.download_outlined,
                label: l10n.messageWindowSaveAll,
                onTap: () async {
                  for (final attachment in message.attachments) {
                    await widget.onSaveAttachment(attachment);
                  }
                },
              ),
            ],
          ),
      ],
      'Ansicht' => [
        _MessageRibbonGroup(
          label: l10n.messageWindowGroupZoom,
          children: [
            _command(
              key: 'message-zoom-out',
              icon: Icons.zoom_out,
              label: l10n.messageWindowZoomOut,
              onTap: () => setState(() => zoom = (zoom - .1).clamp(.8, 1.6)),
            ),
            _command(
              key: 'message-zoom-reset',
              icon: Icons.filter_center_focus,
              label: l10n.messageWindowZoomPercent(100),
              onTap: () => setState(() => zoom = 1),
            ),
            _command(
              key: 'message-zoom-in',
              icon: Icons.zoom_in,
              label: l10n.messageWindowZoomIn,
              onTap: () => setState(() => zoom = (zoom + .1).clamp(.8, 1.6)),
            ),
          ],
        ),
        _MessageRibbonGroup(
          label: l10n.messageWindowGroupHeaders,
          children: [
            _command(
              key: 'message-toggle-details',
              icon: showDetails ? Icons.expand_less : Icons.expand_more,
              label: showDetails
                  ? l10n.messageWindowLessDetails
                  : l10n.messageWindowMoreDetails,
              onTap: () => setState(() => showDetails = !showDetails),
            ),
          ],
        ),
      ],
      _ => _messageGroups(),
    };
    return Container(
      key: const Key('classic-message-ribbon'),
      height: 83,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: groups,
      ),
    );
  }

  List<Widget> _messageGroups() {
    final l10n = context.l10n;
    if (message.draft) {
      return [
        _MessageRibbonGroup(
          label: l10n.messageWindowGroupDraft,
          children: [
            _command(
              key: 'message-edit-draft',
              icon: Icons.edit_outlined,
              label: l10n.messageWindowEditDraft,
              onTap: () => widget.onEditDraft(message),
            ),
          ],
        ),
        _organizationGroup(),
      ];
    }
    return [
      _MessageRibbonGroup(
        label: l10n.messageWindowGroupRespond,
        children: [
          _command(
            key: 'message-window-reply',
            icon: Icons.reply,
            label: l10n.messageWindowReply,
            onTap: () => widget.onReply(message),
          ),
          _command(
            key: 'message-window-reply-all',
            icon: Icons.reply_all,
            label: l10n.messageWindowReplyAll,
            onTap: () => widget.onReplyAll(message),
          ),
          _command(
            key: 'message-window-forward',
            icon: Icons.forward,
            label: l10n.messageWindowForward,
            onTap: () => widget.onForward(message),
          ),
        ],
      ),
      _organizationGroup(),
      _MessageRibbonGroup(
        label: l10n.messageWindowGroupTags,
        children: [
          _command(
            key: 'message-window-toggle-read',
            icon: message.unread
                ? Icons.mark_email_read_outlined
                : Icons.mark_email_unread_outlined,
            label: message.unread
                ? l10n.messageWindowMarkRead
                : l10n.messageWindowMarkUnread,
            onTap: () =>
                updateMessage(message.copyWith(unread: !message.unread)),
          ),
          _command(
            key: 'message-window-toggle-flag',
            icon: message.flagged ? Icons.flag : Icons.outlined_flag,
            label: message.flagged
                ? l10n.messageWindowFlagged
                : l10n.messageWindowFlag,
            active: message.flagged,
            onTap: () =>
                updateMessage(message.copyWith(flagged: !message.flagged)),
          ),
        ],
      ),
    ];
  }

  Widget _organizationGroup() {
    final archive = folderForRole('archive');
    final trash = folderForRole('trash');
    final destinations = widget.folders
        .where(
          (folder) =>
              folder.accountId == message.accountId &&
              folder.id != message.mailboxId,
        )
        .toList(growable: false);
    final l10n = context.l10n;
    return _MessageRibbonGroup(
      label: l10n.messageWindowGroupMove,
      children: [
        _command(
          key: 'message-window-archive',
          icon: Icons.archive_outlined,
          label: l10n.messageWindowArchive,
          enabled: archive != null,
          onTap: archive == null ? null : () => moveTo(archive.id, close: true),
        ),
        PopupMenuButton<String>(
          key: const Key('message-window-move'),
          tooltip: l10n.messageWindowMoveToFolder,
          enabled: destinations.isNotEmpty,
          onSelected: (mailboxId) => moveTo(mailboxId, close: true),
          itemBuilder: (_) => [
            for (final folder in destinations)
              PopupMenuItem(
                value: folder.id,
                child: Text(mailboxDisplayName(context, folder)),
              ),
          ],
          child: _MessageCommandBody(
            icon: Icons.drive_file_move_outlined,
            label: l10n.messageWindowMove,
          ),
        ),
        _command(
          key: 'message-window-delete',
          icon: Icons.delete_outline,
          label: l10n.messageWindowDelete,
          enabled: trash != null,
          onTap: trash == null ? null : () => moveTo(trash.id, close: true),
        ),
      ],
    );
  }

  Widget _command({
    required String key,
    required IconData icon,
    required String label,
    required VoidCallback? onTap,
    bool enabled = true,
    bool active = false,
  }) {
    return InkWell(
      key: Key(key),
      onTap: enabled ? onTap : null,
      child: _MessageCommandBody(
        icon: icon,
        label: label,
        enabled: enabled,
        active: active,
      ),
    );
  }

  Widget _content() {
    final to = message.draft ? message.draftTo : message.toRecipients;
    final cc = message.draft ? message.draftCc : message.ccRecipients;
    final bcc = message.draft ? message.draftBcc : message.bccRecipients;
    final blockedRemoteImages = hasBlockedRemoteImages(message.body);
    final lightBody = showMailOnLightBackground(
      darkTheme: Theme.of(context).brightness == Brightness.dark,
      html: message.body,
      choice: lightBodyChoice,
    );
    final unresolvedImages = hasUnresolvedMessageImages(message.body);
    final hasVisibleText = hasDisplayableMessageText(
      message.body,
      message.plainText,
    );
    final l10n = context.l10n;
    // A message whose complete text is in and empty has nothing to fetch.
    final withoutText = !hasVisibleText && message.contentComplete;
    final canRequestRemoteContent =
        !message.draft &&
        message.accountId != 'personal' &&
        (blockedRemoteImages ||
            unresolvedImages ||
            (!hasVisibleText && !message.contentComplete));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const Key('classic-message-header'),
          padding: const EdgeInsets.fromLTRB(22, 17, 22, 13),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: MaicentaPalette.of(context).border),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.subject.isEmpty
                    ? l10n.messageWindowNoSubject
                    : message.subject,
                style: TextStyle(
                  fontSize: 21 * zoom,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: MaicentaPalette.of(context).selected,
                    child: Text(
                      _initials(message.sender),
                      style: const TextStyle(
                        color: _outlookBlue,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SelectableText(
                          '${message.sender} <${message.email}>',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        if (showDetails) ...[
                          _addressLine(l10n.messageWindowTo, to),
                          if (cc.isNotEmpty) _addressLine('Cc', cc),
                          if (bcc.isNotEmpty) _addressLine('Bcc', bcc),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    message.time,
                    style: TextStyle(
                      fontSize: 11,
                      color: MaicentaPalette.of(context).mutedText,
                    ),
                  ),
                ],
              ),
              MessageAttachments(
                key: const Key('message-window-attachments'),
                message: message,
                onSave: widget.onSaveAttachment,
                onOpen: widget.onOpenAttachment,
              ),
            ],
          ),
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 29),
          color: MaicentaPalette.of(context).chrome,
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  message.draft
                      ? message.draftSynchronized
                            ? l10n.messageWindowImapDraftSynchronized
                            : l10n.messageWindowLocalDraftPending
                      : externalImagesAllowed
                      ? l10n.messageWindowSafeViewImagesLoaded
                      : blockedRemoteImages
                      ? l10n.messageWindowSafeViewImagesBlocked
                      : l10n.messageWindowSafeViewContentBlocked,
                  style: const TextStyle(fontSize: 10.5),
                ),
              ),
              if (canRequestRemoteContent)
                TextButton.icon(
                  key: const Key('message-window-load-external-content'),
                  onPressed: busy ? null : showExternalContent,
                  icon: const Icon(Icons.image_outlined, size: 16),
                  label: Text(
                    blockedRemoteImages || unresolvedImages
                        ? l10n.messageWindowLoadImages
                        : l10n.messageWindowReloadContent,
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              MailBodyAppearanceToggle(
                light: lightBody,
                onChanged: (light) => setState(() => lightBodyChoice = light),
              ),
            ],
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                // Above the scroll view, so that selecting text scrolls
                // along when the pointer reaches the edge or the wheel
                // turns.
                child: SelectionArea(
                  child: SingleChildScrollView(
                    child: MailBodySurface(
                      light: lightBody,
                      padding: const EdgeInsets.fromLTRB(28, 24, 36, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (!hasVisibleText && !externalImagesAllowed) ...[
                            // Only the text of the mail is selectable.
                            SelectionContainer.disabled(
                              child: AnimatedSwitcher(
                                layoutBuilder: Motion.switcherLayout,
                                duration: Motion.of(context, Motion.fast),
                                child: loadingContent && !blockedRemoteImages
                                    ? ContentLoadingLine(
                                        key: const Key(
                                          'message-window-content-loading',
                                        ),
                                        label: l10n.readingLoadingContent,
                                      )
                                    : Text(
                                        blockedRemoteImages
                                            ? l10n.messageWindowOnlyExternalImages
                                            : withoutText
                                            ? l10n.readingMessageWithoutText
                                            : l10n.messageWindowNoLocalText,
                                        key: Key(
                                          withoutText && !blockedRemoteImages
                                              ? 'message-window-without-text'
                                              : 'message-window-no-local-text',
                                        ),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: MaicentaPalette.of(
                                            context,
                                          ).mutedText,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          HtmlWidget(
                            key: const Key('message-window-html-body'),
                            linkifyMailText(
                              relaxMailTableSizing(
                                lightBody
                                    ? message.body
                                    : withoutMailColors(message.body),
                              ),
                            ),
                            factoryBuilder: () => SafeMailWidgetFactory(
                              allowRemoteImages: () => externalImagesAllowed,
                              hoveredLink: hoveredLink,
                              onLinkMenu: (url, position) => showMailLinkMenu(
                                context,
                                url: url,
                                position: position,
                                actions: widget.linkActions,
                              ),
                            ),
                            rebuildTriggers: [
                              externalImagesAllowed,
                              message.body,
                              lightBody,
                            ],
                            textStyle: TextStyle(
                              fontSize: 13.5 * zoom,
                              height: 1.5,
                            ),
                            onTapUrl: (url) =>
                                openMailLink(context, url, widget.linkActions),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 10,
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: LinkTargetBar(hoveredLink: hoveredLink),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _addressLine(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: SelectableText(
        context.l10n.messageWindowAddressLine(
          label,
          value.isEmpty ? context.l10n.messageWindowNotSpecified : value,
        ),
        style: TextStyle(
          fontSize: 11,
          color: MaicentaPalette.of(context).mutedText,
        ),
      ),
    );
  }

  Widget _statusBar() {
    return Container(
      key: const Key('classic-message-status-bar'),
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).subtle,
        border: Border(
          top: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          Text(
            message.unread
                ? context.l10n.messageWindowStatusUnread
                : context.l10n.messageWindowStatusRead,
            style: const TextStyle(fontSize: 10),
          ),
          if (message.flagged) ...[
            const SizedBox(width: 12),
            const Icon(Icons.flag, size: 13, color: Color(0xFFC74432)),
            const SizedBox(width: 3),
            Text(
              context.l10n.messageWindowFlagged,
              style: const TextStyle(fontSize: 10),
            ),
          ],
          const Spacer(),
          Text(
            context.l10n.messageWindowZoomPercent((zoom * 100).round()),
            style: const TextStyle(fontSize: 10),
          ),
        ],
      ),
    );
  }
}

class _MessageRibbonGroup extends StatelessWidget {
  const _MessageRibbonGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 5),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 9,
              color: MaicentaPalette.of(context).mutedText,
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageCommandBody extends StatelessWidget {
  const _MessageCommandBody({
    required this.icon,
    required this.label,
    this.enabled = true,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final bool enabled;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = enabled
        ? Theme.of(context).colorScheme.onSurface
        : Theme.of(context).disabledColor;
    return Container(
      width: 66,
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      color: active ? MaicentaPalette.of(context).selected : Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 23, color: active ? _outlookBlue : color),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 9.5, color: color, height: 1.05),
          ),
        ],
      ),
    );
  }
}

String _initials(String value) {
  final words = value.trim().split(RegExp(r'\s+'));
  if (words.isEmpty || words.first.isEmpty) return '?';
  return words.take(2).map((word) => word[0].toUpperCase()).join();
}
