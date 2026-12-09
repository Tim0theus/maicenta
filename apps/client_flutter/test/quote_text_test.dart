import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_data.dart';
import 'package:maicenta/features/mail/quote_text.dart';
import 'package:maicenta/main.dart';

void main() {
  const longText =
      'Important Notice: This is an automated compliance notification '
      'regarding your verification request.\n\n'
      'You must reply to this email or update your Cloud Console '
      'verification request with changes in order to proceed.';

  test('a reply quotes the whole message, not the list preview', () {
    final quoted = quotedMessage(
      const DemoMessage(
        id: 'm1',
        mailboxId: 'personal.inbox',
        sender: 'API OAuth Dev Verification',
        email: 'verification@example.com',
        subject: 'Your verification request',
        preview: 'Important Notice: This is an automated compliance …',
        body: '<p>ignored when a plain-text part exists</p>',
        plainText: longText,
        time: '16:29',
      ),
    );
    expect(quoted, contains(longText));
    expect(quoted, isNot(contains('…')));
    expect(quoted, contains('Betreff: Your verification request'));
  });

  test('prefers the plain-text part and normalizes its line ends', () {
    expect(
      quoteText(
        plainText: 'Hallo,\r\n\r\n\r\n\r\nzweiter   Absatz.\r\n',
        html: '<p>HTML</p>',
        preview: 'Vorschau …',
      ),
      'Hallo,\n\nzweiter Absatz.',
    );
  });

  test('turns an HTML-only body into readable text', () {
    const html = '''
<html><head><style>p{color:red}</style><title>t</title></head>
<body>
<div style="display:none">Preheader text</div>
<p>Hello Timm,</p>
<p>thank you for your<br>request.</p>
<ul><li>First point</li><li>Second&nbsp;point</li></ul>
<table><tr><td>Name</td><td>Value</td></tr></table>
<script>alert(1)</script>
</body></html>''';
    expect(
      quoteText(plainText: '', html: html, preview: 'Hello …'),
      'Hello Timm,\n\n'
      'thank you for your\nrequest.\n\n'
      '• First point\n\n'
      '• Second point\n\n'
      'Name Value',
    );
  });

  test('falls back to the preview only without any body', () {
    expect(
      quoteText(plainText: ' ', html: '', preview: 'Nur Vorschau'),
      'Nur Vorschau',
    );
  });
}
