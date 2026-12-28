import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/compose/compose_images.dart';
import 'package:maicenta/features/compose/compose_window.dart';
import 'package:maicenta/features/compose/html_to_delta.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/main.dart';

void main() {
  Uint8List png(int seed) => Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13, //
    0x49, 0x48, 0x44, 0x52, 0, 0, 0, 1, 0, 0, 0, seed,
  ]);
  String image([int seed = 1]) => composeImageDataUri('image/png', png(seed));

  /// Lines of the converted HTML with their text only.
  List<String> lines(String html) {
    final document = Document.fromJson(htmlToQuillDelta(html)!.operations);
    final text = document.toPlainText();
    return text.substring(0, text.length - 1).split('\n');
  }

  List<Map<String, dynamic>> convert(String html) =>
      htmlToQuillDelta(html)!.operations;

  test('text written in the composer comes back as it was', () {
    final written = <Map<String, dynamic>>[
      {'insert': 'Hallo  Anna,\n\nhier ist '},
      {
        'insert': 'wichtig',
        'attributes': {
          'bold': true,
          'italic': true,
          'underline': true,
          'strike': true,
          'color': '#0f5fae',
          'background': '#ffff00',
          'font': 'Nunito',
          'size': 'large',
        },
      },
      {'insert': ' und '},
      {
        'insert': 'ein Link',
        'attributes': {'link': 'https://example.org/?a=1&b=2'},
      },
      {'insert': '.\nMitte'},
      {
        'insert': '\n',
        'attributes': {'align': 'center'},
      },
      {'insert': 'Eingerückt'},
      {
        'insert': '\n',
        'attributes': {'indent': 2},
      },
      {'insert': 'Eins'},
      {
        'insert': '\n',
        'attributes': {'list': 'ordered'},
      },
      {'insert': 'Zwei'},
      {
        'insert': '\n',
        'attributes': {'list': 'ordered', 'indent': 1},
      },
      {
        'insert': 'klein',
        'attributes': {'size': 'small'},
      },
      {
        'insert': '\n',
        'attributes': {'list': 'bullet'},
      },
      {
        'insert': 'riesig',
        'attributes': {'size': 'huge'},
      },
      {'insert': '\n'},
    ];
    // The core shows images of a stored message from their data.
    final email = composeEmailHtml([
      ...written,
      {
        'insert': {'image': image()},
        'attributes': {'width': '150', 'link': 'https://example.org'},
      },
      {'insert': '\n'},
    ]);
    final stored = email.html.replaceAll(
      'cid:${email.images.single.contentId}',
      image(),
    );
    final content = htmlToQuillDelta(stored)!;

    expect(content.simplified, isFalse);
    expect(
      Document.fromJson(content.operations).toDelta().toJson(),
      Document.fromJson([
        ...written,
        {
          'insert': {'image': image()},
          'attributes': {'width': '150', 'link': 'https://example.org'},
        },
        {'insert': '\n'},
      ]).toDelta().toJson(),
    );
  });

  test('a signature keeps its lines, bold name, logo and mail link', () {
    final content = htmlToQuillDelta('''
<div>
  <p>Beste Grüße</p>
  <p><b>Timm Muster</b></p>
  <p>Musterstr. 15<br>
     12345 Musterstadt<br>
     <img src="${image()}" width="330" height="60"><br>
     E-Mail: <a href="mailto:timm@example.org"><span style="color:#0563C1">timm@example.org</span></a></p>
</div>''')!;
    final document = Document.fromJson(content.operations);

    expect(content.simplified, isFalse);
    expect(document.toPlainText().split('\n'), [
      'Beste Grüße',
      '',
      'Timm Muster',
      '',
      'Musterstr. 15',
      '12345 Musterstadt',
      Embed.kObjectReplacementCharacter,
      'E-Mail: timm@example.org',
      '',
    ]);
    expect(
      content.operations,
      containsAll([
        {
          'insert': 'Timm Muster',
          'attributes': {'bold': true},
        },
        {
          'insert': {'image': image()},
          'attributes': {'width': '330'},
        },
        {
          'insert': 'timm@example.org',
          'attributes': {'link': 'mailto:timm@example.org', 'color': '#0563c1'},
        },
      ]),
    );
  });

  test('blocks become lines, separated as a browser shows them', () {
    expect(lines('<div>a</div><div>b</div><div><br></div><div>c</div>'), [
      'a',
      'b',
      '',
      'c',
    ]);
    expect(lines('<p>a</p>\n<p>b<br></p><p>&nbsp;</p><p>c</p>'), [
      'a',
      '',
      'b',
      '',
      'c',
    ]);
    // Outlook sets the margins of its paragraphs to zero.
    expect(
      lines('<p style="margin:0cm">a</p><p style="margin:0cm 0cm 8pt">b</p>c'),
      ['a', 'b', 'c'],
    );
    expect(lines('<b> a </b> b\n\t c<span> </span> d '), ['a b c d']);
    expect(lines('<pre>a  b\n  c</pre>'), ['a  b', '  c']);
  });

  test('nested lists keep their levels', () {
    final operations = convert(
      '<ul><li><p>Eins</p><ol><li>Innen</li></ol>weiter</li><li>Zwei</li></ul>',
    );
    expect(operations, [
      {'insert': 'Eins'},
      {
        'insert': '\n',
        'attributes': {'list': 'bullet'},
      },
      {'insert': 'Innen'},
      {
        'insert': '\n',
        'attributes': {'list': 'ordered', 'indent': 1},
      },
      {'insert': 'weiter'},
      {
        'insert': '\n',
        'attributes': {'indent': 1},
      },
      {'insert': 'Zwei'},
      {
        'insert': '\n',
        'attributes': {'list': 'bullet'},
      },
    ]);
  });

  test('headings, quotes and tables become their closest equivalent', () {
    final content = htmlToQuillDelta(
      '<h1>Titel</h1><blockquote>Zitat</blockquote>'
      '<table><tr><td>Name</td><td><b>Wert</b></td></tr>'
      '<tr><td><p>Links</p></td><td><p>Rechts</p></td></tr></table>',
    )!;
    expect(content.simplified, isTrue);
    expect(content.operations.first, {
      'insert': 'Titel',
      'attributes': {'bold': true, 'size': 'huge'},
    });
    expect(
      content.operations,
      contains(
        equals({
          'insert': '\n',
          'attributes': {'indent': 1},
        }),
      ),
    );
    final text = Document.fromJson(content.operations).toPlainText();
    expect(text, contains('Name\tWert\n'));
    expect(text, contains('Links\n\nRechts\n'));
    // A table that only sets the width of the message is no loss.
    expect(
      htmlToQuillDelta(
        '<table><tr><td> </td><td><p>Text</p></td></tr></table>',
      )!.simplified,
      isFalse,
    );
  });

  test('ordinary text colors follow the editor, others stay', () {
    Object? attributes(String style) =>
        convert('<p><span style="$style">x</span></p>').first['attributes'];
    expect(attributes('color:black'), isNull);
    expect(attributes('color:#242424'), isNull);
    expect(attributes('color:rgb(255, 255, 255)'), isNull);
    expect(attributes('background-color:#ffffff'), isNull);
    expect(attributes('color:#002060'), {'color': '#002060'});
    expect(attributes('color:rgba(255,0,0,.5)'), {'color': '#ff0000'});
    expect(attributes('color:#fff;background-color:navy'), {
      'background': '#000080',
      'color': '#ffffff',
    });
  });

  test('nothing hidden, unsafe or from the web is taken over', () {
    final content = htmlToQuillDelta(
      '<div style="display:none">Vorschautext</div><style>p{}</style>'
      '<span style="font-size:0">weg</span>'
      '<a href="javascript:alert(1)">Text</a>'
      '<img src="maicenta-blocked-image:https%3A" width="1" height="1">',
    )!;
    expect(content.operations, [
      {'insert': 'Text'},
      {'insert': '\n'},
    ]);
    expect(content.simplified, isFalse);

    final banner = htmlToQuillDelta(
      '<p>Text<img src="maicenta-blocked-image:https%3A" width="600"></p>',
    )!;
    expect(banner.simplified, isTrue);
    expect(jsonEncode(banner.operations), isNot(contains('image')));
  });

  test('images stay within what a message can carry', () {
    final html = '<p>a<img src="${image(1)}"><img src="${image(2)}"></p>';
    final one = htmlToQuillDelta(html, maxImageBytes: png(1).length)!;
    expect(one.simplified, isTrue);
    expect(one.operations.where((item) => item['insert'] is Map), hasLength(1));
  });

  test('messages without formatting use their plain text', () {
    expect(htmlToQuillDelta(''), isNull);
    expect(htmlToQuillDelta('<html><body>a  b<br/>c</body></html>'), isNull);
    expect(htmlToQuillDelta('<p> </p>'), isNull);
  });

  test('a quote starts with the header of the message', () {
    final quoted = quotedMessageDelta(
      const DemoMessage(
        id: 'm1',
        mailboxId: 'personal.inbox',
        sender: 'Anna',
        email: 'anna@example.org',
        subject: 'Plan',
        preview: '',
        body: '<p>Hallo <b>Timm</b></p>',
        plainText: 'Hallo Timm',
        time: '16:29',
      ),
    )!;
    final document = Document.fromJson(jsonDecode(quoted.deltaJson) as List);
    expect(document.toPlainText(), startsWith('\n\n---'));
    expect(document.toPlainText(), endsWith('Betreff: Plan\n\nHallo Timm\n'));
  });

  test('the email numbers lists and reads colors as the editor shows them', () {
    Map<String, dynamic> item(String list, [int indent = 0]) => {
      'insert': '\n',
      'attributes': {'list': list, if (indent > 0) 'indent': indent},
    };
    final html = quillDeltaToEmailHtml([
      {
        'insert': 'a',
        'attributes': {'color': '#ff0f5fae'},
      },
      item('ordered'),
      {'insert': 'b'},
      item('ordered', 1),
      {'insert': 'c'},
      item('ordered'),
      {'insert': 'Absatz\nd'},
      item('ordered'),
    ]);
    expect(html, contains('color:#0f5fae'));
    expect(RegExp('<ol start="2"').allMatches(html), hasLength(1));
    expect(html.indexOf('<ol start="2"'), greaterThan(html.indexOf('>b<')));
    expect(html.indexOf('<ol start="2"'), lessThan(html.indexOf('>c<')));
  });

  test('dark text colors are shown lighter in a dark editor', () {
    final navy = readableOnDark(const ColorAttribute('#002060'));
    expect(navy.color!.computeLuminance(), greaterThan(0.18));
    expect(readableOnDark(const ColorAttribute('#ffaa00')), const TextStyle());
    expect(
      readableOnDark(const BackgroundAttribute('#002060')),
      const TextStyle(),
    );
  });
}
