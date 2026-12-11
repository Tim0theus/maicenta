import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Extensions of files that can run code when opened. Such attachments are
/// only saved, never opened from a mail with a single click.
const _codeExtensions = {
  // macOS
  'app', 'command', 'tool', 'terminal', 'pkg', 'mpkg', 'dmg', 'scpt',
  'scptd', 'applescript', 'workflow', 'action', 'definition', 'osax',
  'prefpane', 'kext', 'plugin', 'webloc', 'inetloc', 'fileloc',
  // Windows
  'exe', 'msi', 'msp', 'bat', 'cmd', 'com', 'scr', 'pif', 'cpl', 'ps1',
  'psm1', 'vbs', 'vbe', 'js', 'jse', 'wsf', 'wsh', 'hta', 'lnk', 'reg',
  'url', 'appx', 'msix', 'gadget',
  // Linux and cross-platform
  'sh', 'bash', 'zsh', 'csh', 'ksh', 'fish', 'run', 'bin', 'desktop',
  'appimage', 'deb', 'rpm', 'jar', 'py', 'pyw', 'pl', 'rb', 'php',
};

/// Whether opening [fileName] could run code, judged by its extension.
bool attachmentMayRunCode(String fileName) {
  final name = fileName.trim().toLowerCase();
  final dot = name.lastIndexOf('.');
  if (dot < 0 || dot == name.length - 1) return false;
  return _codeExtensions.contains(name.substring(dot + 1));
}

/// [fileName] without path separators and control characters, so it stays
/// inside the folder it is written to.
String safeAttachmentFileName(String fileName) {
  final cleaned = fileName
      .replaceAll(RegExp(r'[/\\:\x00-\x1f\x7f]'), '_')
      .trim()
      .replaceFirst(RegExp(r'^\.+'), '');
  return cleaned.isEmpty ? 'attachment' : cleaned;
}

/// Opens a file in the system's default app; replaced in tests.
@visibleForTesting
Future<bool> Function(Uri file) attachmentLauncher = launchUrl;

/// The folder below which opened attachments are written; replaced in tests.
@visibleForTesting
Future<Directory> Function() attachmentViewRoot = () async =>
    Directory('${(await getTemporaryDirectory()).path}/maicenta-attachments');

/// Opens the file at [path] in the system's default app; `false` when no
/// app is set up for it.
Future<bool> openAttachmentFile(String path) =>
    attachmentLauncher(Uri.file(path));

bool _clearedEarlierViews = false;

/// A fresh path to write [fileName] to for viewing. Each attachment gets a
/// folder of its own, so two files with the same name do not clash. Copies
/// opened in earlier sessions are removed the first time.
Future<String> attachmentViewPath(String fileName) async {
  final root = await attachmentViewRoot();
  if (!_clearedEarlierViews) {
    _clearedEarlierViews = true;
    try {
      if (root.existsSync()) await root.delete(recursive: true);
    } on FileSystemException {
      // A viewer may still hold a file open; it is removed next time.
    }
  }
  await root.create(recursive: true);
  final folder = await root.createTemp('view-');
  return '${folder.path}${Platform.pathSeparator}'
      '${safeAttachmentFileName(fileName)}';
}
