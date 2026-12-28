import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/flutter_quill.dart';

import '../../l10n/l10n.dart';

/// Largest image the composer takes into the text, as the core accepts it.
const maxComposeImageBytes = 10 * 1024 * 1024;

/// Most images one message carries inside its text.
const maxComposeImages = 20;

/// An image inside the composed text, sent as a part of the message that the
/// HTML refers to by [contentId].
class ComposeInlineImage {
  const ComposeInlineImage({
    required this.contentId,
    required this.contentType,
    required this.bytes,
  });

  /// Lowercase `local@domain`, referred to as `cid:` in the HTML.
  final String contentId;
  final String contentType;
  final Uint8List bytes;
}

/// The MIME type of PNG, JPEG, and GIF data, the formats every mail program
/// shows; `null` for anything else.
String? composeImageContentType(Uint8List bytes) {
  bool startsWith(List<int> prefix) {
    if (bytes.length < prefix.length) return false;
    for (var index = 0; index < prefix.length; index += 1) {
      if (bytes[index] != prefix[index]) return false;
    }
    return true;
  }

  if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
    return 'image/png';
  }
  if (startsWith(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (startsWith(ascii.encode('GIF87a')) ||
      startsWith(ascii.encode('GIF89a'))) {
    return 'image/gif';
  }
  return null;
}

/// The `data:` URL an image is kept as inside the editor document, so a
/// draft keeps it without a file of its own.
String composeImageDataUri(String contentType, Uint8List bytes) =>
    'data:$contentType;base64,${base64Encode(bytes)}';

final Map<String, ({String type, Uint8List bytes})> _decodedImages = {};

/// Type and bytes of an image kept by [composeImageDataUri]; `null` when
/// [source] is no such image, for example a web address from pasted HTML.
({String type, Uint8List bytes})? decodeComposeImage(String source) {
  final cached = _decodedImages.remove(source);
  if (cached != null) {
    _decodedImages[source] = cached;
    return cached;
  }
  final match = RegExp(
    r'^data:(image/(?:png|jpeg|gif));base64,',
  ).matchAsPrefix(source);
  if (match == null) return null;
  final Uint8List bytes;
  try {
    bytes = base64Decode(source.substring(match.end));
  } on FormatException {
    return null;
  }
  final type = composeImageContentType(bytes);
  if (type == null || type != match.group(1)) return null;
  final decoded = (type: type, bytes: bytes);
  _decodedImages[source] = decoded;
  // Decoding is costly while the editor rebuilds; keep the recent images.
  while (_decodedImages.length > maxComposeImages + 4) {
    _decodedImages.remove(_decodedImages.keys.first);
  }
  return decoded;
}

/// Width or height of an image in pixels from its Quill attribute; `null`
/// if it has none.
int? composeImageLength(Object? value) {
  final length = int.tryParse('${value ?? ''}');
  return length == null || length < 1 || length > 4096 ? null : length;
}

/// A content ID for the image at [index], built from its bytes so the same
/// image used twice is sent once.
String composeImageContentId(int index, Uint8List bytes) {
  final digest = sha256.convert(bytes).toString().substring(0, 16);
  return 'image-$index.$digest@maicenta';
}

/// Shows images of the composed text: those kept as data scaled to the
/// editor, others as a note that they are not sent.
class ComposeImageEmbedBuilder extends EmbedBuilder {
  const ComposeImageEmbedBuilder();

  @override
  String get key => BlockEmbed.imageType;

  @override
  bool get expanded => false;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final source = '${embedContext.node.value.data}';
    final image = decodeComposeImage(source);
    if (image == null) return const _UnavailableComposeImage();
    final attributes = embedContext.node.style.attributes;
    final width = composeImageLength(attributes[Attribute.width.key]?.value);
    final height = composeImageLength(attributes[Attribute.height.key]?.value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 480),
        child: Image.memory(
          image.bytes,
          key: const Key('compose-inline-image'),
          width: width?.toDouble(),
          height: height?.toDouble(),
          fit: BoxFit.contain,
          gaplessPlayback: true,
          filterQuality: FilterQuality.medium,
          errorBuilder: (context, error, stackTrace) =>
              const _UnavailableComposeImage(),
        ),
      ),
    );
  }
}

class _UnavailableComposeImage extends StatelessWidget {
  const _UnavailableComposeImage();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Tooltip(
      message: context.l10n.composeImageNotSentHint,
      child: Container(
        key: const Key('compose-unavailable-image'),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.image_not_supported_outlined,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              context.l10n.composeImageNotSent,
              style: TextStyle(color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
