import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/compose/compose_images.dart';
import 'package:maicenta/features/compose/compose_window.dart';

void main() {
  test('converts supported Quill formatting to conservative email HTML', () {
    final html = quillDeltaToEmailHtml([
      {'insert': 'Hallo '},
      {
        'insert': 'Welt',
        'attributes': {
          'bold': true,
          'color': '#0f5fae',
          'font': 'Arial',
          'size': 'large',
        },
      },
      {
        'insert': '\n',
        'attributes': {'align': 'center'},
      },
      {'insert': 'Erster Punkt'},
      {
        'insert': '\n',
        'attributes': {'list': 'ordered'},
      },
    ]);

    expect(html, contains('<strong>'));
    expect(html, contains('color:#0f5fae'));
    expect(html, contains('font-family:Arial'));
    expect(html, contains('font-size:18px'));
    expect(html, contains('text-align:center'));
    expect(html, contains('<ol'));
    expect(html, contains('<li'));
  });

  test('escapes content and rejects unsafe composer links', () {
    final html = quillDeltaToEmailHtml([
      {
        'insert': '<script>alert(1)</script>',
        'attributes': {'link': 'javascript:alert(1)'},
      },
      {'insert': '\n'},
    ]);

    expect(html, contains('&lt;script&gt;'));
    expect(html, isNot(contains('<script>')));
    expect(html, isNot(contains('href="javascript:')));
  });

  test('sends images inside the text along with the message', () {
    final png = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, //
      0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, 1,
    ]);
    final image = composeImageDataUri('image/png', png);
    final email = composeEmailHtml([
      {'insert': 'Siehe Bild:\n'},
      {
        'insert': {'image': image},
      },
      {'insert': '\n'},
      {
        'insert': {'image': image},
      },
      {
        'insert': {'image': 'https://tracker.example/pixel.png'},
      },
      {'insert': '\n'},
    ]);

    expect(email.images, hasLength(1), reason: 'the same image goes once');
    final sent = email.images.single;
    expect(sent.contentType, 'image/png');
    expect(sent.bytes, png);
    expect(
      sent.contentId,
      matches(RegExp(r'^image-1\.[0-9a-f]{16}@maicenta$')),
    );
    expect(
      RegExp(
        'src="cid:${RegExp.escape(sent.contentId)}"',
      ).allMatches(email.html),
      hasLength(2),
    );
    expect(email.html, isNot(contains('data:')));
    expect(email.html, isNot(contains('tracker.example')));
  });

  test('only takes PNG, JPEG, and GIF data as images', () {
    expect(
      composeImageContentType(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
      'image/jpeg',
    );
    expect(
      composeImageContentType(Uint8List.fromList('GIF89a'.codeUnits)),
      'image/gif',
    );
    expect(
      composeImageContentType(Uint8List.fromList('<svg/>'.codeUnits)),
      isNull,
    );
    expect(
      decodeComposeImage('data:image/png;base64,${'R0lGODlh'}'),
      isNull,
      reason: 'GIF data declared as PNG',
    );
  });
}
