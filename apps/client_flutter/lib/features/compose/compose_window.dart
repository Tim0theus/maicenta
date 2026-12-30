import 'dart:async';
import 'dart:convert';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:quill_native_bridge/quill_native_bridge.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../workspace/floating_windows.dart';
import '../workspace/motion.dart';
import 'compose_images.dart';
import 'recipient_field.dart';
import 'recipient_suggestions.dart';

const _outlookBlue = Color(0xFF0F6CBD);

enum ComposeDisposition { sent, draft }

/// One selectable sender: an account's primary address or one of its
/// send-as aliases.
class ComposeSender {
  const ComposeSender({
    required this.accountId,
    required this.address,
    required this.label,
  });

  final String accountId;
  final String address;
  final String label;

  /// Unique value for menus; one account can offer several addresses.
  String get key => '$accountId\u0000${address.toLowerCase()}';
}

/// Fallback sender when no account offers one.
List<ComposeSender> _personalComposeSenders() => [
  ComposeSender(
    accountId: 'personal',
    address: 'demo@maicenta.local',
    label: appL10n.composePersonalSender('demo@maicenta.local'),
  ),
];

class ComposeResult {
  const ComposeResult({
    required this.disposition,
    required this.accountId,
    required this.fromAddress,
    required this.to,
    required this.cc,
    required this.bcc,
    required this.subject,
    required this.plainText,
    required this.htmlText,
    required this.attachments,
    required this.highImportance,
    required this.editorDeltaJson,
    this.inlineImages = const [],
  });

  final ComposeDisposition disposition;
  final String accountId;

  /// Address the message is sent from: the account address or an alias.
  final String fromAddress;
  final String to;
  final String cc;
  final String bcc;
  final String subject;
  final String plainText;
  final String htmlText;
  final List<ComposeAttachment> attachments;
  bool get hasAttachment => attachments.isNotEmpty;
  List<String> get attachmentPaths => attachments
      .where((attachment) => attachment.path.isNotEmpty)
      .map((attachment) => attachment.path)
      .toList(growable: false);
  List<String> get storedAttachmentIds => attachments
      .map((attachment) => attachment.storedAttachmentId)
      .whereType<String>()
      .toList(growable: false);
  final bool highImportance;
  final String editorDeltaJson;

  /// Images inside the text that [htmlText] refers to by content ID.
  final List<ComposeInlineImage> inlineImages;

  Future<void> releaseSecurityScopedResources() async {
    for (final attachment in attachments) {
      final bookmark = attachment.securityScopedBookmark;
      if (bookmark == null || bookmark.isEmpty) continue;
      try {
        await DesktopDrop.instance.stopAccessingSecurityScopedResource(
          bookmark: bookmark,
        );
      } on Object {
        // The operating system releases remaining scopes when the app exits.
      }
    }
  }
}

class ComposeAttachment {
  const ComposeAttachment({
    required this.path,
    required this.name,
    required this.size,
    this.storedAttachmentId,
    this.securityScopedBookmark,
  });

  final String path;
  final String name;
  final int size;
  final String? storedAttachmentId;
  final Uint8List? securityScopedBookmark;
}

Future<ComposeResult?> showComposeWindow(
  BuildContext context, {
  String initialTo = '',
  String initialSubject = '',
  String initialBody = '',
  String initialCc = '',
  String initialBcc = '',
  String initialAccountId = '',
  String initialFromAddress = '',
  String initialEditorDeltaJson = '',
  List<ComposeAttachment> initialAttachments = const [],
  bool initialHighImportance = false,
  List<ComposeSender> senders = const [],
  Future<void> Function(ComposeAttachment attachment)? onOpenAttachment,
  List<RecipientSuggestion> recipientSuggestions = const [],
  ValueChanged<RecipientSuggestion>? onForgetRecipient,
}) async {
  Widget window(BuildContext _) => ComposeWindow(
    initialTo: initialTo,
    initialSubject: initialSubject,
    initialBody: initialBody,
    initialCc: initialCc,
    initialBcc: initialBcc,
    initialAccountId: initialAccountId,
    initialFromAddress: initialFromAddress,
    initialEditorDeltaJson: initialEditorDeltaJson,
    initialAttachments: initialAttachments,
    initialHighImportance: initialHighImportance,
    senders: senders,
    onOpenAttachment: onOpenAttachment,
    recipientSuggestions: recipientSuggestions,
    onForgetRecipient: onForgetRecipient,
  );
  return showFloatingWindow<ComposeResult>(
    context,
    title: composeWindowTitle(context, initialSubject),
    icon: Icons.edit_outlined,
    size: const Size(980, 760),
    builder: window,
    fallback: () => showMaicentaDialog<ComposeResult>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) =>
          Dialog.fullscreen(child: window(dialogContext)),
    ),
  );
}

/// The title of a compose window: its subject, once there is one.
String composeWindowTitle(BuildContext context, String subject) =>
    subject.trim().isEmpty ? context.l10n.ribbonNewMail : subject.trim();

class ComposeWindow extends StatefulWidget {
  const ComposeWindow({
    super.key,
    this.initialTo = '',
    this.initialSubject = '',
    this.initialBody = '',
    this.initialCc = '',
    this.initialBcc = '',
    this.initialAccountId = '',
    this.initialFromAddress = '',
    this.initialEditorDeltaJson = '',
    this.initialAttachments = const [],
    this.initialHighImportance = false,
    this.senders = const [],
    this.onOpenAttachment,
    this.recipientSuggestions = const [],
    this.onForgetRecipient,
  });

  final String initialTo;
  final String initialSubject;
  final String initialBody;
  final String initialCc;
  final String initialBcc;
  final String initialAccountId;

  /// Preferred sender address within [initialAccountId], e.g. the alias a
  /// replied-to message was addressed to. Falls back to the first sender of
  /// the account when it is not offered.
  final String initialFromAddress;
  final String initialEditorDeltaJson;
  final List<ComposeAttachment> initialAttachments;
  final bool initialHighImportance;

  /// Selectable senders; a personal fallback sender is offered when empty.
  final List<ComposeSender> senders;

  /// Opens an attachment for viewing; without it, the cards only list the
  /// files.
  final Future<void> Function(ComposeAttachment attachment)? onOpenAttachment;

  /// Addresses offered while typing in the To, Cc and Bcc fields.
  final List<RecipientSuggestion> recipientSuggestions;

  /// Removes an address the user wrote to before from the suggestions.
  final ValueChanged<RecipientSuggestion>? onForgetRecipient;

  @override
  State<ComposeWindow> createState() => _ComposeWindowState();
}

class _ComposeWindowState extends State<ComposeWindow> {
  late final QuillController editorController;
  final TextEditingController toController = TextEditingController();
  final TextEditingController ccController = TextEditingController();
  final TextEditingController bccController = TextEditingController();
  final TextEditingController subjectController = TextEditingController();
  final FocusNode editorFocus = FocusNode();
  final ScrollController editorScroll = ScrollController();
  final ScrollController attachmentScroll = ScrollController();

  bool showCc = false;
  bool showBcc = false;
  final List<ComposeAttachment> attachments = [];
  bool highImportance = false;
  String activeTab = 'Nachricht';
  late ComposeSender selectedSender;
  String get selectedAccountId => selectedSender.accountId;
  late final List<ComposeSender> senders = widget.senders.isEmpty
      ? _personalComposeSenders()
      : widget.senders;
  String? validationMessage;
  late List<RecipientSuggestion> recipientSuggestions =
      widget.recipientSuggestions;
  bool draggingFiles = false;
  bool handedOffSecurityScopes = false;

  @override
  void initState() {
    super.initState();
    final preferredAddress = widget.initialFromAddress.trim().toLowerCase();
    selectedSender =
        senders
            .where(
              (sender) =>
                  sender.accountId == widget.initialAccountId &&
                  sender.address.toLowerCase() == preferredAddress,
            )
            .firstOrNull ??
        senders
            .where((sender) => sender.accountId == widget.initialAccountId)
            .firstOrNull ??
        senders.first;
    toController.text = widget.initialTo;
    ccController.text = widget.initialCc;
    bccController.text = widget.initialBcc;
    subjectController.text = widget.initialSubject;
    subjectController.addListener(_showSubjectAsTitle);
    showCc = widget.initialCc.isNotEmpty;
    showBcc = widget.initialBcc.isNotEmpty;
    attachments.addAll(widget.initialAttachments);
    highImportance = widget.initialHighImportance;
    editorController = QuillController(
      document: initialDocument(),
      selection: const TextSelection.collapsed(offset: 0),
      config: QuillControllerConfig(
        // Marked experimental in flutter_quill 11; the only hook that runs
        // before pasted HTML turns a copied image into a web address.
        // ignore: experimental_member_use
        clipboardConfig: QuillClipboardConfig(
          // ignore: experimental_member_use
          onClipboardPaste: _pasteClipboardImage,
        ),
      ),
    );
  }

  /// Inserts an image from the clipboard into the text. Copied text, also
  /// text that comes with a picture of itself as from a spreadsheet, is left
  /// to the editor's own paste.
  Future<bool> _pasteClipboardImage() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text ?? '';
    final onlyAddress = RegExp(r'^\s*(https?|file)://\S+\s*$').hasMatch(text);
    if (text.trim().isNotEmpty && !onlyAddress) return false;
    final Uint8List? bytes;
    try {
      bytes = await readClipboardImage();
    } on Object {
      return false;
    }
    if (bytes == null || !mounted) return false;
    insertImage(bytes);
    return true;
  }

  /// Places [bytes] as an image at the cursor if the message can take it,
  /// otherwise says why not.
  void insertImage(Uint8List bytes) {
    final contentType = composeImageContentType(bytes);
    String? problem;
    final images = composeEmailHtml(
      editorController.document.toDelta().toJson(),
    ).images;
    if (contentType == null) {
      problem = context.l10n.composeImageUnsupported;
    } else if (bytes.length > maxComposeImageBytes) {
      problem = context.l10n.composeImageTooLarge;
    } else if (images.length >= maxComposeImages) {
      problem = context.l10n.composeTooManyImages;
    } else if (_attachedBytes() + _imageBytes(images) + bytes.length >
        maxComposeTotalBytes) {
      problem = context.l10n.composeImagesTooLarge;
    }
    if (problem != null) {
      setState(() => validationMessage = problem);
      return;
    }
    final selection = editorController.selection;
    final index = selection.isValid ? selection.start : 0;
    final length = selection.isValid ? selection.end - selection.start : 0;
    editorController.replaceText(
      index,
      length,
      BlockEmbed.image(composeImageDataUri(contentType!, bytes)),
      TextSelection.collapsed(offset: index + 1),
    );
    if (validationMessage != null) setState(() => validationMessage = null);
  }

  int _attachedBytes() =>
      attachments.fold<int>(0, (sum, item) => sum + item.size);

  static int _imageBytes(List<ComposeInlineImage> images) =>
      images.fold<int>(0, (sum, image) => sum + image.bytes.length);

  Document initialDocument() {
    if (widget.initialEditorDeltaJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(widget.initialEditorDeltaJson);
        if (decoded is List<dynamic>) {
          return Document.fromJson(decoded);
        }
      } on Object {
        // Older drafts fall back to their persisted plain-text body.
      }
    }
    final document = Document();
    if (widget.initialBody.isNotEmpty) {
      document.insert(0, widget.initialBody);
    }
    return document;
  }

  @override
  void dispose() {
    if (!handedOffSecurityScopes) {
      unawaited(_releaseSecurityScopes(attachments));
    }
    editorController.dispose();
    toController.dispose();
    ccController.dispose();
    bccController.dispose();
    subjectController.dispose();
    editorFocus.dispose();
    editorScroll.dispose();
    attachmentScroll.dispose();
    super.dispose();
  }

  /// The floating window the composer is in, if any.
  FloatingWindowController? window;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final current = FloatingWindowScope.maybeOf(context);
    if (current == window) return;
    window = current;
    // The window's close button and Escape ask about the draft, too.
    current?.onCloseRequested = closeWindow;
    current?.setActions([
      IconButton(
        key: const Key('compose-quick-save-draft'),
        tooltip: context.l10n.composeSaveDraft,
        visualDensity: VisualDensity.compact,
        onPressed: saveDraft,
        icon: const Icon(Icons.save_outlined, size: 17),
      ),
    ]);
  }

  void _showSubjectAsTitle() =>
      window?.setTitle(composeWindowTitle(context, subjectController.text));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: MaicentaPalette.of(context).window,
      body: DropTarget(
        key: const Key('compose-file-drop-target'),
        onDragEntered: (_) => setState(() => draggingFiles = true),
        onDragExited: (_) => setState(() => draggingFiles = false),
        onDragDone: (details) {
          setState(() => draggingFiles = false);
          unawaited(_acceptDroppedFiles(details.files));
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                // A floating window has its own title bar.
                if (window == null)
                  _ComposeTitleBar(
                    onSaveDraft: saveDraft,
                    onClose: closeWindow,
                  ),
                _ComposeTabs(
                  activeTab: activeTab,
                  onSelected: (tab) => setState(() => activeTab = tab),
                ),
                _buildRibbon(),
                if (validationMessage != null)
                  Container(
                    width: double.infinity,
                    color: MaicentaPalette.of(context).warning,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 7,
                    ),
                    child: Text(
                      validationMessage!,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                _buildEnvelope(),
                AnimatedSize(
                  duration: Motion.of(context, Motion.fast),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: attachments.isEmpty
                      ? const SizedBox(width: double.infinity)
                      : Container(
                          key: const Key('classic-compose-attachments'),
                          width: double.infinity,
                          // Many attachments wrap onto further rows; beyond
                          // four rows they scroll, so the text keeps room.
                          constraints: const BoxConstraints(maxHeight: 142),
                          decoration: BoxDecoration(
                            color: MaicentaPalette.of(context).pane,
                            border: Border(
                              bottom: BorderSide(
                                color: MaicentaPalette.of(context).border,
                              ),
                            ),
                          ),
                          child: Scrollbar(
                            controller: attachmentScroll,
                            child: SingleChildScrollView(
                              controller: attachmentScroll,
                              padding: const EdgeInsets.fromLTRB(18, 5, 12, 5),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 5,
                                children: [
                                  for (final (index, attachment)
                                      in attachments.indexed)
                                    _ComposeAttachmentTile(
                                      key: Key('compose-attachment-$index'),
                                      attachment: attachment,
                                      onOpen: widget.onOpenAttachment,
                                      onRemove: () => removeAttachment(index),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
                Expanded(
                  child: Container(
                    key: const Key('classic-compose-editor-area'),
                    color: MaicentaPalette.of(context).window,
                    child: QuillEditor(
                      key: const Key('compose-editor'),
                      controller: editorController,
                      focusNode: editorFocus,
                      scrollController: editorScroll,
                      config: QuillEditorConfig(
                        padding: const EdgeInsets.fromLTRB(22, 20, 28, 24),
                        placeholder: context.l10n.composeEditorPlaceholder,
                        expands: true,
                        embedBuilders: const [ComposeImageEmbedBuilder()],
                        customStyleBuilder:
                            Theme.of(context).brightness == Brightness.dark
                            ? readableOnDark
                            : null,
                      ),
                    ),
                  ),
                ),
                _ComposeStatusBar(controller: editorController),
              ],
            ),
            if (draggingFiles)
              IgnorePointer(
                child: Container(
                  key: const Key('compose-file-drop-overlay'),
                  margin: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: MaicentaPalette.of(
                      context,
                    ).window.withValues(alpha: 0.94),
                    border: Border.all(color: _outlookBlue, width: 2),
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.file_download_outlined,
                          size: 48,
                          color: _outlookBlue,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.l10n.composeDropFilesHere,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: _outlookBlue,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(context.l10n.composeDropFilesHint),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnvelope() {
    final l10n = context.l10n;
    return Container(
      key: const Key('classic-compose-envelope'),
      color: MaicentaPalette.of(context).window,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 112,
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.only(top: 11),
                  child: FilledButton.icon(
                    key: const Key('compose-send'),
                    onPressed: sendMessage,
                    icon: const Icon(Icons.send, size: 19),
                    label: Text(
                      l10n.composeSend,
                      key: const Key('compose-send-label'),
                      maxLines: 1,
                      softWrap: false,
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(96, 54),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      backgroundColor: _outlookBlue,
                      shape: const RoundedRectangleBorder(),
                    ),
                  ),
                ),
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  _AddressRow(
                    label: l10n.composeFrom,
                    child: DropdownButton<String>(
                      key: const Key('compose-from'),
                      value: selectedSender.key,
                      isDense: true,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (final sender in senders)
                          DropdownMenuItem(
                            value: sender.key,
                            child: Text(
                              sender.label,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        final sender = senders
                            .where((sender) => sender.key == value)
                            .firstOrNull;
                        if (sender != null) {
                          setState(() => selectedSender = sender);
                        }
                      },
                    ),
                  ),
                  _AddressRow(
                    label: l10n.composeTo,
                    child: Row(
                      children: [
                        Expanded(
                          child: RecipientField(
                            fieldKey: const Key('compose-to'),
                            controller: toController,
                            autofocus: true,
                            hintText: l10n.composeToHint,
                            suggestions: recipientSuggestions,
                            onForget: widget.onForgetRecipient == null
                                ? null
                                : forgetRecipient,
                          ),
                        ),
                        TextButton(
                          key: const Key('compose-show-cc'),
                          onPressed: () => setState(() => showCc = !showCc),
                          child: const Text('Cc'),
                        ),
                        TextButton(
                          key: const Key('compose-show-bcc'),
                          onPressed: () => setState(() => showBcc = !showBcc),
                          child: const Text('Bcc'),
                        ),
                      ],
                    ),
                  ),
                  if (showCc)
                    _AddressRow(
                      label: 'Cc',
                      child: RecipientField(
                        fieldKey: const Key('compose-cc'),
                        controller: ccController,
                        hintText: l10n.composeCcHint,
                        suggestions: recipientSuggestions,
                        onForget: widget.onForgetRecipient == null
                            ? null
                            : forgetRecipient,
                      ),
                    ),
                  if (showBcc)
                    _AddressRow(
                      label: 'Bcc',
                      child: RecipientField(
                        fieldKey: const Key('compose-bcc'),
                        controller: bccController,
                        hintText: l10n.composeBccHint,
                        suggestions: recipientSuggestions,
                        onForget: widget.onForgetRecipient == null
                            ? null
                            : forgetRecipient,
                      ),
                    ),
                  _AddressRow(
                    label: l10n.composeSubject,
                    child: TextField(
                      key: const Key('compose-subject'),
                      controller: subjectController,
                      decoration: InputDecoration(
                        hintText: l10n.composeSubjectHint,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRibbon() {
    final l10n = context.l10n;
    late final Widget content;
    if (activeTab == 'Datei') {
      content = Row(
        children: [
          _ComposeRibbonGroup(
            label: l10n.composeGroupDraft,
            child: Row(
              children: [
                _ComposeCommand(
                  key: const Key('compose-ribbon-save-draft'),
                  icon: Icons.save_outlined,
                  label: l10n.composeSave,
                  onTap: saveDraft,
                ),
                _ComposeCommand(
                  key: const Key('compose-file-close'),
                  icon: Icons.close,
                  label: l10n.composeClose,
                  onTap: closeWindow,
                ),
              ],
            ),
          ),
        ],
      );
    } else if (activeTab == 'Optionen') {
      content = Row(
        children: [
          _ComposeRibbonGroup(
            label: l10n.composeGroupShowFields,
            child: Row(
              children: [
                _ComposeCommand(
                  key: const Key('compose-ribbon-cc'),
                  icon: Icons.group_outlined,
                  label: 'Cc',
                  active: showCc,
                  onTap: () => setState(() => showCc = !showCc),
                ),
                _ComposeCommand(
                  key: const Key('compose-ribbon-bcc'),
                  icon: Icons.visibility_off_outlined,
                  label: 'Bcc',
                  active: showBcc,
                  onTap: () => setState(() => showBcc = !showBcc),
                ),
              ],
            ),
          ),
          _ComposeRibbonGroup(
            label: l10n.composeGroupFollowUp,
            child: _importanceCommand(),
          ),
        ],
      );
    } else if (activeTab == 'Einfügen') {
      content = Row(
        children: [
          _ComposeRibbonGroup(
            label: l10n.composeGroupInclude,
            child: Row(
              children: [
                _ComposeCommand(
                  key: const Key('compose-attach'),
                  icon: Icons.attach_file,
                  label: l10n.composeAttachFile,
                  onTap: () => attachFiles(),
                ),
                _ComposeCommand(
                  key: const Key('compose-insert-image'),
                  icon: Icons.image_outlined,
                  label: l10n.composeInsertImage,
                  onTap: () => pickImage(),
                ),
                _ComposeCommand(
                  key: const Key('compose-signature'),
                  icon: Icons.badge_outlined,
                  label: l10n.composeSignature,
                  onTap: insertSignature,
                ),
              ],
            ),
          ),
          Expanded(
            child: _ComposeRibbonGroup(
              label: l10n.composeGroupTextAndLinks,
              child: _formattingToolbar(),
            ),
          ),
        ],
      );
    } else if (activeTab == 'Text formatieren') {
      content = Row(
        children: [
          Expanded(
            child: _ComposeRibbonGroup(
              label: l10n.composeGroupFontAndParagraph,
              child: _formattingToolbar(),
            ),
          ),
        ],
      );
    } else {
      content = Row(
        children: [
          _ComposeRibbonGroup(
            label: l10n.composeGroupInclude,
            child: Row(
              children: [
                _ComposeCommand(
                  key: const Key('compose-attach'),
                  icon: Icons.attach_file,
                  label: l10n.composeAttachFile,
                  onTap: () => attachFiles(),
                ),
                _ComposeCommand(
                  key: const Key('compose-signature'),
                  icon: Icons.badge_outlined,
                  label: l10n.composeSignature,
                  onTap: insertSignature,
                ),
              ],
            ),
          ),
          _ComposeRibbonGroup(
            label: l10n.composeGroupTags,
            child: _importanceCommand(),
          ),
          Expanded(
            child: _ComposeRibbonGroup(
              label: l10n.composeGroupText,
              child: _formattingToolbar(),
            ),
          ),
        ],
      );
    }
    return Container(
      key: const Key('classic-compose-ribbon'),
      height: 86,
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 3, 6, 2),
        child: content,
      ),
    );
  }

  Widget _importanceCommand() {
    return _ComposeCommand(
      key: const Key('compose-importance'),
      icon: Icons.priority_high,
      label: highImportance
          ? context.l10n.composeHighPriority
          : context.l10n.composeImportance,
      active: highImportance,
      onTap: () => setState(() {
        highImportance = !highImportance;
        validationMessage = highImportance
            ? context.l10n.composeMarkedImportant
            : null;
      }),
    );
  }

  Widget _formattingToolbar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: QuillSimpleToolbar(
        controller: editorController,
        config: QuillSimpleToolbarConfig(
          multiRowsDisplay: false,
          showFontFamily: true,
          showFontSize: true,
          showBoldButton: true,
          showItalicButton: true,
          showUnderLineButton: true,
          showStrikeThrough: true,
          showColorButton: true,
          showBackgroundColorButton: true,
          showAlignmentButtons: true,
          showListNumbers: true,
          showListBullets: true,
          showIndent: true,
          showLink: true,
          showUndo: true,
          showRedo: true,
          showClearFormat: true,
          showHeaderStyle: false,
          showInlineCode: false,
          showCodeBlock: false,
          showQuote: false,
          showListCheck: false,
          showSearchButton: false,
          showSubscript: false,
          showSuperscript: false,
          decoration: BoxDecoration(color: MaicentaPalette.of(context).chrome),
        ),
      ),
    );
  }

  void insertSignature() {
    final selection = editorController.selection;
    final insertionPoint = selection.isValid
        ? selection.extentOffset
        : editorController.document.length - 1;
    final signature =
        '\n\n${context.l10n.composeSignatureClosing}\nTimotheus\n';
    editorController.replaceText(
      insertionPoint,
      0,
      signature,
      TextSelection.collapsed(offset: insertionPoint + signature.length),
    );
    editorFocus.requestFocus();
  }

  Future<void> attachFiles() async {
    late final List<XFile> selected;
    try {
      selected = await openFiles(
        confirmButtonText: context.l10n.composeAttachConfirm,
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () =>
            validationMessage = context.l10n.composeFilePickerFailed('$error'),
      );
      return;
    }
    if (!mounted || selected.isEmpty) return;
    await _addAttachmentFiles(selected);
  }

  /// Lets the user choose a picture file and places it in the text.
  Future<void> pickImage() async {
    final XFile? file;
    try {
      file = await openFile(
        acceptedTypeGroups: [
          XTypeGroup(
            label: context.l10n.composeImageFiles,
            extensions: const ['png', 'jpg', 'jpeg', 'gif'],
            mimeTypes: const ['image/png', 'image/jpeg', 'image/gif'],
            uniformTypeIdentifiers: const [
              'public.png',
              'public.jpeg',
              'com.compuserve.gif',
            ],
          ),
        ],
        confirmButtonText: context.l10n.composeInsertImageConfirm,
      );
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () =>
            validationMessage = context.l10n.composeFilePickerFailed('$error'),
      );
      return;
    }
    if (file == null || !mounted) return;
    try {
      if (await file.length() > maxComposeImageBytes) {
        if (!mounted) return;
        setState(() => validationMessage = context.l10n.composeImageTooLarge);
        return;
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      insertImage(bytes);
      editorFocus.requestFocus();
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => validationMessage = context.l10n.composeFileUnreadable(
          file!.name,
          '$error',
        ),
      );
    }
  }

  Future<void> _acceptDroppedFiles(List<DropItem> droppedItems) async {
    final files = droppedItems.whereType<DropItemFile>().toList();
    if (files.length != droppedItems.length && mounted) {
      setState(
        () => validationMessage = context.l10n.composeFoldersNotAttachable,
      );
    }
    final startedScopes = <String, Uint8List>{};
    for (final file in files) {
      final bookmark = file.extraAppleBookmark;
      if (bookmark == null || bookmark.isEmpty) continue;
      try {
        final started = await DesktopDrop.instance
            .startAccessingSecurityScopedResource(bookmark: bookmark);
        if (started) startedScopes[file.path] = bookmark;
      } on Object {
        // Non-macOS platforms do not need a security-scoped resource.
      }
    }
    final accepted = await _addAttachmentFiles(
      files,
      securityScopes: startedScopes,
    );
    for (final entry in startedScopes.entries) {
      if (accepted.contains(entry.key)) continue;
      try {
        await DesktopDrop.instance.stopAccessingSecurityScopedResource(
          bookmark: entry.value,
        );
      } on Object {
        // Best-effort cleanup; the operating system also releases it on exit.
      }
    }
  }

  Future<Set<String>> _addAttachmentFiles(
    Iterable<XFile> selected, {
    Map<String, Uint8List> securityScopes = const {},
  }) async {
    final additions = <ComposeAttachment>[];
    final acceptedPaths = <String>{};
    var totalSize =
        _attachedBytes() +
        _imageBytes(
          composeEmailHtml(editorController.document.toDelta().toJson()).images,
        );
    for (final file in selected) {
      if (attachments.any((attachment) => attachment.path == file.path) ||
          additions.any((attachment) => attachment.path == file.path)) {
        continue;
      }
      if (attachments.length + additions.length >= 10) {
        setState(
          () => validationMessage = context.l10n.composeTooManyAttachments,
        );
        break;
      }
      late final int size;
      try {
        size = await file.length();
      } on Object catch (error) {
        if (!mounted) return acceptedPaths;
        setState(
          () => validationMessage = context.l10n.composeFileUnreadable(
            file.name,
            '$error',
          ),
        );
        continue;
      }
      if (totalSize + size > maxComposeTotalBytes) {
        if (!mounted) return acceptedPaths;
        setState(
          () => validationMessage = context.l10n.composeAttachmentsTooLarge,
        );
        break;
      }
      additions.add(
        ComposeAttachment(
          path: file.path,
          name: file.name,
          size: size,
          securityScopedBookmark: securityScopes[file.path],
        ),
      );
      acceptedPaths.add(file.path);
      totalSize += size;
    }
    if (!mounted || additions.isEmpty) return acceptedPaths;
    setState(() {
      attachments.addAll(additions);
      validationMessage = null;
    });
    return acceptedPaths;
  }

  void removeAttachment(int index) {
    final attachment = attachments.removeAt(index);
    setState(() {});
    unawaited(_releaseSecurityScopes([attachment]));
  }

  Future<void> _releaseSecurityScopes(Iterable<ComposeAttachment> items) async {
    for (final attachment in items) {
      final bookmark = attachment.securityScopedBookmark;
      if (bookmark == null || bookmark.isEmpty) continue;
      try {
        await DesktopDrop.instance.stopAccessingSecurityScopedResource(
          bookmark: bookmark,
        );
      } on Object {
        // Best-effort cleanup; the operating system also releases it on exit.
      }
    }
  }

  void saveDraft() {
    closeFloatingWindow(context, composeResult(ComposeDisposition.draft));
  }

  void forgetRecipient(RecipientSuggestion suggestion) {
    final forget = widget.onForgetRecipient;
    if (forget == null) return;
    setState(() {
      recipientSuggestions = [
        for (final item in recipientSuggestions)
          if (item.key != suggestion.key) item,
      ];
    });
    forget(suggestion);
  }

  void sendMessage() {
    if (toController.text.trim().isEmpty) {
      setState(() => validationMessage = context.l10n.composeRecipientRequired);
      return;
    }
    if (subjectController.text.trim().isEmpty) {
      setState(() => validationMessage = context.l10n.composeSubjectRequired);
      return;
    }
    closeFloatingWindow(context, composeResult(ComposeDisposition.sent));
  }

  ComposeResult composeResult(ComposeDisposition disposition) {
    handedOffSecurityScopes = true;
    final delta = editorController.document.toDelta().toJson();
    final email = composeEmailHtml(delta);
    return ComposeResult(
      disposition: disposition,
      accountId: selectedAccountId,
      fromAddress: selectedSender.address,
      to: toController.text.trim(),
      cc: ccController.text.trim(),
      bcc: bccController.text.trim(),
      subject: subjectController.text.trim().isEmpty
          ? context.l10n.composeNoSubject
          : subjectController.text.trim(),
      plainText: composePlainText(editorController.document),
      htmlText: email.html,
      attachments: List.unmodifiable(attachments),
      highImportance: highImportance,
      editorDeltaJson: jsonEncode(delta),
      inlineImages: email.images,
    );
  }

  void closeWindow() {
    if (editorController.document.toPlainText().trim().isEmpty &&
        toController.text.trim().isEmpty &&
        subjectController.text.trim().isEmpty) {
      closeFloatingWindow<ComposeResult>(context);
      return;
    }
    showMaicentaDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.l10n.composeSaveDraftQuestion),
        content: Text(context.l10n.composeSaveDraftPrompt),
        actions: [
          TextButton(
            onPressed: () {
              closeDialog(dialogContext);
              closeFloatingWindow<ComposeResult>(context);
            },
            child: Text(context.l10n.composeDiscard),
          ),
          FilledButton(
            onPressed: () {
              closeDialog(dialogContext);
              closeFloatingWindow(
                context,
                composeResult(ComposeDisposition.draft),
              );
            },
            child: Text(context.l10n.composeSaveDraft),
          ),
        ],
      ),
    );
  }
}

class _ComposeTitleBar extends StatelessWidget {
  const _ComposeTitleBar({required this.onSaveDraft, required this.onClose});

  final VoidCallback onSaveDraft;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('classic-compose-title-bar'),
      height: 39,
      padding: const EdgeInsets.only(left: 8),
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).chrome,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.mail_outline, color: _outlookBlue, size: 17),
          IconButton(
            key: const Key('compose-quick-save-draft'),
            tooltip: context.l10n.composeSaveDraft,
            visualDensity: VisualDensity.compact,
            onPressed: onSaveDraft,
            icon: Icon(
              Icons.save_outlined,
              color: Theme.of(context).colorScheme.onSurface,
              size: 17,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            context.l10n.composeWindowTitle,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          IconButton(
            key: const Key('compose-close'),
            tooltip: context.l10n.composeCloseWindow,
            onPressed: onClose,
            icon: Icon(
              Icons.close,
              color: Theme.of(context).colorScheme.onSurface,
              size: 18,
            ),
          ),
        ],
      ),
    );
  }
}

class _ComposeTabs extends StatelessWidget {
  const _ComposeTabs({required this.activeTab, required this.onSelected});

  final String activeTab;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    const tabs = [
      'Datei',
      'Nachricht',
      'Text formatieren',
      'Einfügen',
      'Optionen',
    ];
    return Container(
      key: const Key('classic-compose-tabs'),
      height: 31,
      padding: const EdgeInsets.only(left: 6),
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).window,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          for (final tab in tabs)
            InkWell(
              key: Key('compose-tab-$tab'),
              onTap: () => onSelected(tab),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: activeTab == tab
                          ? _outlookBlue
                          : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Text(
                  _tabLabel(context, tab),
                  style: TextStyle(
                    fontSize: 12,
                    color: tab == 'Datei'
                        ? _outlookBlue
                        : Theme.of(context).colorScheme.onSurface,
                    fontWeight: activeTab == tab
                        ? FontWeight.w600
                        : FontWeight.normal,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tabs are identified by their German names, which also form their keys.
String _tabLabel(BuildContext context, String tab) => switch (tab) {
  'Datei' => context.l10n.composeTabFile,
  'Text formatieren' => context.l10n.composeTabFormatText,
  'Einfügen' => context.l10n.composeTabInsert,
  'Optionen' => context.l10n.composeTabOptions,
  _ => context.l10n.composeTabMessage,
};

class _AddressRow extends StatelessWidget {
  const _AddressRow({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 35),
      padding: const EdgeInsets.only(left: 11, right: 9),
      decoration: BoxDecoration(
        color: MaicentaPalette.of(context).window,
        border: Border(
          bottom: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 61,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: MaicentaPalette.of(context).mutedText,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }
}

class _ComposeRibbonGroup extends StatelessWidget {
  const _ComposeRibbonGroup({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 78,
      padding: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        border: Border(
          right: BorderSide(color: MaicentaPalette.of(context).border),
        ),
      ),
      child: Column(
        children: [
          Expanded(child: child),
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

/// One attached file above the text. A click opens it for viewing, the
/// cross removes it from the message.
class _ComposeAttachmentTile extends StatefulWidget {
  const _ComposeAttachmentTile({
    super.key,
    required this.attachment,
    required this.onOpen,
    required this.onRemove,
  });

  final ComposeAttachment attachment;
  final Future<void> Function(ComposeAttachment attachment)? onOpen;
  final VoidCallback onRemove;

  @override
  State<_ComposeAttachmentTile> createState() => _ComposeAttachmentTileState();
}

class _ComposeAttachmentTileState extends State<_ComposeAttachmentTile> {
  bool hovered = false;

  /// Shows a spinner while the file is copied and handed to the viewer.
  bool opening = false;

  Future<void> open() async {
    final onOpen = widget.onOpen;
    if (onOpen == null || opening) return;
    setState(() => opening = true);
    try {
      await onOpen(widget.attachment);
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    final attachment = widget.attachment;
    final canOpen = widget.onOpen != null;
    final highlighted = canOpen && hovered;
    final label = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 15,
          height: 15,
          child: AnimatedSwitcher(
            layoutBuilder: Motion.switcherLayout,
            duration: Motion.of(context, Motion.fast),
            child: opening
                ? const CircularProgressIndicator(
                    key: ValueKey('opening'),
                    strokeWidth: 1.6,
                  )
                : const Icon(
                    Icons.insert_drive_file_outlined,
                    key: ValueKey('file'),
                    size: 15,
                    color: _outlookBlue,
                  ),
          ),
        ),
        const SizedBox(width: 6),
        // Very long names are cut; the tooltip names the whole file.
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: Text(
            '${attachment.name} · ${formatFileSize(attachment.size)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              color: highlighted ? _outlookBlue : null,
              decoration: highlighted ? TextDecoration.underline : null,
              decorationColor: _outlookBlue,
            ),
          ),
        ),
        const SizedBox(width: 2),
      ],
    );
    return AnimatedContainer(
      duration: Motion.of(context, Motion.fast),
      height: 28,
      decoration: BoxDecoration(
        color: highlighted
            ? Color.alphaBlend(
                _outlookBlue.withValues(alpha: 0.08),
                palette.window,
              )
            : palette.window,
        border: Border.all(color: highlighted ? _outlookBlue : palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canOpen)
            Tooltip(
              message: context.l10n.composeOpenAttachment(attachment.name),
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                onEnter: (_) => setState(() => hovered = true),
                onExit: (_) => setState(() => hovered = false),
                child: GestureDetector(
                  key: const Key('compose-attachment-open'),
                  behavior: HitTestBehavior.opaque,
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: label,
                  ),
                ),
              ),
            )
          else
            Tooltip(
              message: attachment.name,
              child: Padding(
                padding: const EdgeInsets.only(left: 8),
                child: label,
              ),
            ),
          IconButton(
            tooltip: context.l10n.composeRemoveAttachment,
            visualDensity: VisualDensity.compact,
            onPressed: widget.onRemove,
            hoverColor: palette.danger.withValues(alpha: 0.12),
            icon: const Icon(Icons.close, size: 14),
          ),
        ],
      ),
    );
  }
}

class _ComposeCommand extends StatelessWidget {
  const _ComposeCommand({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 72,
        color: active
            ? MaicentaPalette.of(context).warning
            : Colors.transparent,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 20,
              color: active
                  ? const Color(0xFFC74432)
                  : Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(height: 3),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComposeStatusBar extends StatelessWidget {
  const _ComposeStatusBar({required this.controller});

  final QuillController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => Container(
        key: const Key('classic-compose-status-bar'),
        height: 23,
        padding: const EdgeInsets.symmetric(horizontal: 9),
        decoration: BoxDecoration(
          color: MaicentaPalette.of(context).subtle,
          border: Border(
            top: BorderSide(color: MaicentaPalette.of(context).border),
          ),
        ),
        child: Row(
          children: [
            Text(
              context.l10n.composeHtmlMail,
              style: const TextStyle(fontSize: 10),
            ),
            const SizedBox(width: 18),
            Text(
              context.l10n.composeWordCount(
                controller.document
                    .toPlainText()
                    .trim()
                    .split(RegExp(r'\s+'))
                    .where((word) => word.isNotEmpty)
                    .length,
              ),
              style: const TextStyle(fontSize: 10),
            ),
            const SizedBox(width: 18),
            Text(
              context.l10n.composeDraftLocal,
              style: const TextStyle(fontSize: 10),
            ),
            const Spacer(),
            const Icon(Icons.shield_outlined, size: 13),
            const SizedBox(width: 4),
            Text(
              context.l10n.composeNoExternalContent,
              style: const TextStyle(fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

String formatFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Reads the image on the clipboard; replaced in tests.
@visibleForTesting
Future<Uint8List?> Function() readClipboardImage = () async {
  final bridge = QuillNativeBridge();
  if (!await bridge.isSupported(QuillNativeBridgeFeature.getClipboardImage)) {
    return null;
  }
  return bridge.getClipboardImage();
};

/// Shows dark text colors lighter in a dark editor, such as the navy of many
/// signatures. The message keeps the color itself.
@visibleForTesting
TextStyle readableOnDark(Attribute<dynamic> attribute) {
  if (attribute.key != Attribute.color.key) return const TextStyle();
  final match = RegExp(
    r'^#(?:[0-9A-Fa-f]{2})?([0-9A-Fa-f]{6})$',
  ).firstMatch('${attribute.value}');
  if (match == null) return const TextStyle();
  final color = Color(0xFF000000 | int.parse(match.group(1)!, radix: 16));
  if (color.computeLuminance() >= 0.18) return const TextStyle();
  final hsl = HSLColor.fromColor(color);
  return TextStyle(color: hsl.withLightness(0.72).toColor());
}

/// Attachments and images inside the text of one message together.
const maxComposeTotalBytes = 18 * 1024 * 1024;

/// The text of [document] without the placeholders of its images.
String composePlainText(Document document) => document
    .toPlainText()
    .replaceAll(Embed.kObjectReplacementCharacter, '')
    .trim();

/// Converts the subset of Quill Delta supported by the visible composer
/// toolbar into conservative email HTML. The Rust core sanitizes this result
/// again before local persistence or SMTP delivery.
String quillDeltaToEmailHtml(List<Map<String, dynamic>> operations) =>
    composeEmailHtml(operations).html;

/// Like [quillDeltaToEmailHtml], also giving the images inside the text: the
/// HTML refers to them by content ID, to be sent along with it. An image the
/// composer does not hold itself, as one from pasted web content, is left
/// out.
({String html, List<ComposeInlineImage> images}) composeEmailHtml(
  List<Map<String, dynamic>> operations,
) {
  final output = StringBuffer();
  final line = StringBuffer();
  final images = <String, ComposeInlineImage>{};
  final numbering = _ListNumbering();

  for (final operation in operations) {
    final inserted = operation['insert'];
    final attributes = _deltaAttributes(operation['attributes']);
    if (inserted is Map && inserted.containsKey(BlockEmbed.imageType)) {
      final source = '${inserted[BlockEmbed.imageType]}';
      final decoded = decodeComposeImage(source);
      if (decoded == null) continue;
      final image = images.putIfAbsent(
        source,
        () => ComposeInlineImage(
          contentId: composeImageContentId(images.length + 1, decoded.bytes),
          contentType: decoded.type,
          bytes: decoded.bytes,
        ),
      );
      final element =
          '<img src="cid:${image.contentId}" alt="" ${_imageSize(attributes)}>';
      final link = attributes['link']?.toString();
      line.write(
        _safeLink(link)
            ? '<a href="${_escapeHtmlAttribute(link!)}">$element</a>'
            : element,
      );
      continue;
    }
    if (inserted is! String) {
      line.write(
        '<span>${_escapeHtml(appL10n.composeUnsupportedContent)}</span>',
      );
      continue;
    }
    final segments = inserted.split('\n');
    for (var index = 0; index < segments.length; index += 1) {
      final segment = segments[index];
      if (segment.isNotEmpty) {
        line.write(_formatInlineEmailHtml(segment, attributes));
      }
      if (index < segments.length - 1) {
        _writeEmailLine(
          output,
          line.toString(),
          attributes,
          number: numbering.next(attributes),
        );
        line.clear();
      }
    }
  }
  if (line.isNotEmpty) {
    _writeEmailLine(output, line.toString(), const {});
  }

  final html =
      '<!doctype html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width,initial-scale=1">'
      '</head><body style="margin:0;padding:16px;font-family:Arial,sans-serif;'
      'font-size:14px;line-height:1.5;color:#242424">$output</body></html>';
  return (html: html, images: List.unmodifiable(images.values));
}

Map<String, dynamic> _deltaAttributes(Object? value) {
  if (value is! Map) return const {};
  return value.map((key, value) => MapEntry(key.toString(), value));
}

/// Numbers the lines of ordered lists as the editor shows them. Every line
/// is a list of its own in the HTML, so each says which number it has.
class _ListNumbering {
  final Map<int, int> _counts = {};

  int next(Map<String, dynamic> attributes) {
    final list = attributes['list']?.toString();
    if (list == null) {
      _counts.clear();
      return 1;
    }
    final indent = int.tryParse('${attributes['indent'] ?? 0}') ?? 0;
    final ordered = list == 'ordered';
    _counts.removeWhere(
      (level, _) => level > indent || (!ordered && level == indent),
    );
    if (!ordered) return 1;
    return _counts[indent] = (_counts[indent] ?? 0) + 1;
  }
}

/// Size of an image in the HTML: the one it had in a quoted message, never
/// wider than the window of the reader.
String _imageSize(Map<String, dynamic> attributes) {
  final width = composeImageLength(attributes['width']);
  final height = composeImageLength(attributes['height']);
  if (width != null) {
    return 'width="$width" style="width:${width}px;max-width:100%;height:auto"';
  }
  if (height != null) {
    return 'height="$height" style="height:${height}px;max-width:100%"';
  }
  return 'style="max-width:100%;height:auto"';
}

String _formatInlineEmailHtml(String text, Map<String, dynamic> attributes) {
  var content = _escapeHtml(text);
  final styles = <String>[];
  final color = _cssColor(attributes['color']);
  final background = _cssColor(attributes['background']);
  final font = attributes['font']?.toString();
  final size = attributes['size']?.toString();
  if (color != null) styles.add('color:$color');
  if (background != null) styles.add('background-color:$background');
  if (font != null && RegExp(r'^[A-Za-z0-9 _,-]{1,80}$').hasMatch(font)) {
    // The reader may not have the font; without others, a serif one shows.
    final alone =
        !font.contains(',') &&
        !const {
          'arial',
          'serif',
          'sans-serif',
          'monospace',
        }.contains(font.toLowerCase());
    styles.add('font-family:$font${alone ? ',Arial,sans-serif' : ''}');
  }
  final fontSize = switch (size) {
    'small' => '11px',
    'large' => '18px',
    'huge' => '26px',
    _ => null,
  };
  if (fontSize != null) styles.add('font-size:$fontSize');
  if (styles.isNotEmpty) {
    content = '<span style="${styles.join(';')}">$content</span>';
  }
  if (attributes['bold'] == true) content = '<strong>$content</strong>';
  if (attributes['italic'] == true) content = '<em>$content</em>';
  if (attributes['underline'] == true) content = '<u>$content</u>';
  if (attributes['strike'] == true) content = '<s>$content</s>';

  final link = attributes['link']?.toString();
  if (_safeLink(link)) {
    content = '<a href="${_escapeHtmlAttribute(link!)}">$content</a>';
  }
  return content;
}

void _writeEmailLine(
  StringBuffer output,
  String content,
  Map<String, dynamic> attributes, {
  int number = 1,
}) {
  final styles = <String>['margin:0 0 8px', 'white-space:pre-wrap'];
  final alignment = attributes['align']?.toString();
  if (const {'center', 'right', 'justify'}.contains(alignment)) {
    styles.add('text-align:$alignment');
  }
  final indent = int.tryParse(attributes['indent']?.toString() ?? '') ?? 0;
  if (indent > 0) styles.add('margin-left:${indent.clamp(1, 8) * 30}px');
  final safeContent = content.isEmpty ? '<br>' : content;
  final style = styles.join(';');
  switch (attributes['list']?.toString()) {
    case 'ordered':
      output.write(
        '<ol${number > 1 ? ' start="$number"' : ''} style="margin:0 0 8px"><li style="$style">$safeContent</li></ol>',
      );
    case 'bullet':
      output.write(
        '<ul style="margin:0 0 8px"><li style="$style">$safeContent</li></ul>',
      );
    default:
      output.write('<p style="$style">$safeContent</p>');
  }
}

/// A color of the editor for CSS; `null` if it is none. The color picker
/// gives `#AARRGGBB`, which CSS would read as `#RRGGBBAA`.
String? _cssColor(Object? value) {
  final color = value?.toString();
  if (color == null ||
      !RegExp(r'^(#[0-9A-Fa-f]{3,8}|rgba?\([0-9., %]+\))$').hasMatch(color)) {
    return null;
  }
  return color.startsWith('#') && color.length == 9
      ? '#${color.substring(3)}'
      : color;
}

bool _safeLink(String? value) {
  if (value == null) return false;
  final uri = Uri.tryParse(value);
  return uri != null && const {'http', 'https', 'mailto'}.contains(uri.scheme);
}

String _escapeHtml(String value) => value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#39;');

String _escapeHtmlAttribute(String value) => _escapeHtml(value);
