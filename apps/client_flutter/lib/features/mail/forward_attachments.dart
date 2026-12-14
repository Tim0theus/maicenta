import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../compose/compose_window.dart';
import 'attachment_viewer.dart';
import 'mail_data.dart';

/// The folder below which attachments of forwarded messages are copied;
/// replaced in tests.
@visibleForTesting
Future<Directory> Function() forwardAttachmentRoot = () async =>
    Directory('${(await getTemporaryDirectory()).path}/maicenta-forwards');

bool _clearedEarlierForwards = false;

/// Copies of a message's attachments for a forward. The copies are sent and
/// stored like files the user picked; [dispose] removes them afterwards.
class ForwardedAttachments {
  const ForwardedAttachments._(this._folder, this.attachments, this.failed);

  static const none = ForwardedAttachments._(null, [], []);

  final Directory? _folder;

  /// The attachments the forward starts with.
  final List<ComposeAttachment> attachments;

  /// File names of attachments that could not be copied.
  final List<String> failed;

  /// Removes the copies once the forward was sent, saved, or discarded.
  Future<void> dispose() async {
    final folder = _folder;
    if (folder == null) return;
    try {
      if (folder.existsSync()) await folder.delete(recursive: true);
    } on FileSystemException {
      // Removed with the copies of earlier sessions next time.
    }
  }
}

/// Copies [attachments] of a message into a folder of their own, through
/// [export], which writes an attachment from the profile or downloads it
/// from the server first.
///
/// An attachment that cannot be copied is left out and named in
/// [ForwardedAttachments.failed], so the forward can still be written.
Future<ForwardedAttachments> copyForwardedAttachments(
  List<MailAttachmentData> attachments,
  Future<void> Function(String attachmentId, String destinationPath) export,
) async {
  if (attachments.isEmpty) return ForwardedAttachments.none;
  final root = await forwardAttachmentRoot();
  if (!_clearedEarlierForwards) {
    _clearedEarlierForwards = true;
    try {
      if (root.existsSync()) await root.delete(recursive: true);
    } on FileSystemException {
      // A file may still be open; it is removed next time.
    }
  }
  await root.create(recursive: true);
  final folder = await root.createTemp('forward-');
  final copied = <ComposeAttachment>[];
  final failed = <String>[];
  final usedNames = <String>{};
  for (final attachment in attachments) {
    final name = _uniqueName(
      safeAttachmentFileName(attachment.fileName),
      usedNames,
    );
    final path = '${folder.path}${Platform.pathSeparator}$name';
    try {
      await export(attachment.id, path);
      copied.add(
        ComposeAttachment(
          path: path,
          name: attachment.fileName,
          size: attachment.sizeBytes,
        ),
      );
    } on Object {
      failed.add(attachment.fileName);
    }
  }
  return ForwardedAttachments._(folder, copied, failed);
}

/// [name], or `name (2).ext` and so on when a message holds two
/// attachments with the same name.
String _uniqueName(String name, Set<String> used) {
  var candidate = name;
  final dot = name.lastIndexOf('.');
  final stem = dot > 0 ? name.substring(0, dot) : name;
  final extension = dot > 0 ? name.substring(dot) : '';
  for (var count = 2; !used.add(candidate.toLowerCase()); count++) {
    candidate = '$stem ($count)$extension';
  }
  return candidate;
}
