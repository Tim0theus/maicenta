import 'package:flutter/material.dart';

import '../../app_theme.dart';
import '../../l10n/l10n.dart';
import '../compose/compose_window.dart' show formatFileSize;
import '../workspace/motion.dart';
import 'mail_data.dart';

/// The attachments of the shown message, as a row of cards right under its
/// header so they are visible without scrolling past the text.
///
/// While the attachments of a mail that has some are not downloaded yet, a
/// short note says so instead.
class MessageAttachments extends StatelessWidget {
  const MessageAttachments({
    super.key,
    required this.message,
    required this.onSave,
  });

  final DemoMessage message;
  final ValueChanged<MailAttachmentData> onSave;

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
                    onTap: () => onSave(attachment),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _AttachmentCard extends StatefulWidget {
  const _AttachmentCard({required this.attachment, required this.onTap});

  final MailAttachmentData attachment;
  final VoidCallback onTap;

  @override
  State<_AttachmentCard> createState() => _AttachmentCardState();
}

class _AttachmentCardState extends State<_AttachmentCard> {
  bool hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = MaicentaPalette.of(context);
    final primary = Theme.of(context).colorScheme.primary;
    final attachment = widget.attachment;
    final size = formatFileSize(attachment.sizeBytes);
    return Tooltip(
      message: attachment.availableLocally
          ? l10n.readingSaveAs
          : l10n.readingDownloadAndSave,
      waitDuration: const Duration(milliseconds: 400),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('message-attachment-${attachment.id}'),
          onTap: widget.onTap,
          onHover: (value) => setState(() => hovered = value),
          hoverColor: Colors.transparent,
          borderRadius: BorderRadius.circular(5),
          child: AnimatedContainer(
            duration: Motion.of(context, Motion.fast),
            curve: Curves.easeOut,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: hovered
                  ? Color.alphaBlend(
                      primary.withValues(alpha: 0.08),
                      palette.pane,
                    )
                  : palette.pane,
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: hovered
                    ? primary.withValues(alpha: 0.6)
                    : palette.border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  attachmentIcon(attachment),
                  size: 20,
                  color: maicentaPrimaryBlue,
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
                        attachment.availableLocally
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
                const SizedBox(width: 6),
                AnimatedScale(
                  scale: hovered ? 1.15 : 1,
                  duration: Motion.of(context, Motion.fast),
                  child: Icon(
                    attachment.availableLocally
                        ? Icons.download_outlined
                        : Icons.cloud_download_outlined,
                    size: 18,
                    color: hovered ? primary : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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
