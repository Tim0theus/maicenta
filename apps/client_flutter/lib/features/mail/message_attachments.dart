import 'package:material_ui/material_ui.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../compose/compose_window.dart' show formatFileSize;
import '../workspace/motion.dart';
import 'mail_data.dart';

/// The attachments of the shown message, as a row of cards right under its
/// header so they are visible without scrolling past the text.
///
/// A click on a card opens the attachment; the arrow next to it offers
/// opening and saving. While the attachments of a mail that has some are not
/// downloaded yet, a short note says so instead.
class MessageAttachments extends StatelessWidget {
  const MessageAttachments({
    super.key,
    required this.message,
    required this.onSave,
    this.onOpen,
  });

  final DemoMessage message;
  final ValueChanged<MailAttachmentData> onSave;

  /// Opens an attachment for viewing; without it, a click saves.
  final Future<void> Function(MailAttachmentData attachment)? onOpen;

  @override
  Widget build(BuildContext context) {
    final palette = MaicentaPalette.of(context);
    if (message.attachments.isEmpty) {
      if (!message.hasAttachment) return const SizedBox.shrink();
      return Padding(
        key: const Key('remote-attachment-pending'),
        padding: const EdgeInsets.only(top: 12),
        child: Row(
          children: [
            Icon(
              Icons.cloud_download_outlined,
              size: 17,
              color: palette.mutedText,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                context.l10n.readingAttachmentPending,
                style: TextStyle(fontSize: 11, color: palette.mutedText),
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      key: const Key('message-attachments'),
      padding: const EdgeInsets.only(top: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth > 280
              ? 280.0
              : constraints.maxWidth;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final attachment in message.attachments)
                SizedBox(
                  width: width,
                  child: _AttachmentCard(
                    attachment: attachment,
                    onOpen: onOpen,
                    onSave: () => onSave(attachment),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

enum _AttachmentAction { open, save }

class _AttachmentCard extends StatefulWidget {
  const _AttachmentCard({
    required this.attachment,
    required this.onOpen,
    required this.onSave,
  });

  final MailAttachmentData attachment;
  final Future<void> Function(MailAttachmentData attachment)? onOpen;
  final VoidCallback onSave;

  @override
  State<_AttachmentCard> createState() => _AttachmentCardState();
}

class _AttachmentCardState extends State<_AttachmentCard> {
  bool hovered = false;

  /// Shows a spinner while the attachment is fetched and handed to the
  /// viewer, which can take a moment for one still on the server.
  bool opening = false;

  Future<void> open() async {
    final onOpen = widget.onOpen;
    if (onOpen == null) {
      widget.onSave();
      return;
    }
    if (opening) return;
    setState(() => opening = true);
    try {
      await onOpen(widget.attachment);
    } finally {
      if (mounted) setState(() => opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final attachment = widget.attachment;
    final local = attachment.availableLocally;
    final size = formatFileSize(attachment.sizeBytes);
    final canOpen = widget.onOpen != null;
    return MouseRegion(
      onEnter: (_) => setState(() => hovered = true),
      onExit: (_) => setState(() => hovered = false),
      child: AnimatedContainer(
        duration: Motion.of(context, Motion.fast),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          color: hovered
              ? Color.alphaBlend(primary.withValues(alpha: 0.08), palette.pane)
              : palette.pane,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: hovered ? primary.withValues(alpha: 0.6) : palette.border,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: canOpen
                      ? local
                            ? l10n.attachmentOpen
                            : l10n.attachmentDownloadAndOpen
                      : local
                      ? l10n.readingSaveAs
                      : l10n.readingDownloadAndSave,
                  waitDuration: const Duration(milliseconds: 400),
                  child: InkWell(
                    key: Key('message-attachment-${attachment.id}'),
                    onTap: open,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 20,
                            child: opening
                                ? const Padding(
                                    padding: EdgeInsets.all(2),
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    attachmentIcon(attachment),
                                    size: 20,
                                    color: maicentaPrimaryBlue,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  attachment.fileName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  local
                                      ? l10n.readingAttachmentDetails(
                                          attachment.contentType,
                                          size,
                                        )
                                      : l10n.readingAttachmentDetailsOnServer(
                                          attachment.contentType,
                                          size,
                                        ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: palette.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              AnimatedContainer(
                duration: Motion.of(context, Motion.fast),
                width: 1,
                height: 26,
                color: hovered
                    ? primary.withValues(alpha: 0.4)
                    : palette.border,
              ),
              PopupMenuButton<_AttachmentAction>(
                key: Key('message-attachment-menu-${attachment.id}'),
                tooltip: l10n.attachmentMoreActions,
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(
                  minimumSize: const Size(30, 40),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.horizontal(
                      right: Radius.circular(5),
                    ),
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  size: 18,
                  color: hovered ? primary : null,
                ),
                onSelected: (action) => switch (action) {
                  _AttachmentAction.open => open(),
                  _AttachmentAction.save => widget.onSave(),
                },
                itemBuilder: (context) => [
                  if (canOpen)
                    PopupMenuItem(
                      key: const Key('attachment-action-open'),
                      value: _AttachmentAction.open,
                      child: _ActionRow(
                        icon: Icons.visibility_outlined,
                        label: l10n.attachmentOpen,
                      ),
                    ),
                  PopupMenuItem(
                    key: const Key('attachment-action-save'),
                    value: _AttachmentAction.save,
                    child: _ActionRow(
                      icon: local
                          ? Icons.download_outlined
                          : Icons.cloud_download_outlined,
                      label: local
                          ? l10n.readingSaveAs
                          : l10n.readingDownloadAndSave,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18),
      const SizedBox(width: 10),
      Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
    ],
  );
}

/// A file-type icon for [attachment], from its content type or file name.
IconData attachmentIcon(MailAttachmentData attachment) {
  final type = attachment.contentType.toLowerCase();
  final name = attachment.fileName.toLowerCase();
  if (type == 'application/pdf' || name.endsWith('.pdf')) {
    return Icons.picture_as_pdf_outlined;
  }
  if (type.startsWith('image/')) return Icons.image_outlined;
  if (type.startsWith('audio/')) return Icons.audio_file_outlined;
  if (type.startsWith('video/')) return Icons.video_file_outlined;
  if (type.contains('zip') || name.endsWith('.zip')) {
    return Icons.folder_zip_outlined;
  }
  return Icons.insert_drive_file_outlined;
}
