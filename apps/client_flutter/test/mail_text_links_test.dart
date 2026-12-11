import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_text_links.dart';

void main() {
  test('links the web addresses of a plain-text mail', () {
    expect(
      linkifyMailText(
        '<div>Plan: https://example.org/plan.<br>Mehr auf www.example.org</div>',
      ),
      '<div>Plan: <a href="https://example.org/plan">https://example.org/plan</a>.'
      '<br>Mehr auf <a href="https://www.example.org">www.example.org</a></div>',
    );
  });

  test('ends addresses at escaped brackets and keeps escaped ampersands', () {
    expect(
      linkifyMailText('Hilfe&lt;https://aka.ms/x?a=1&amp;b=2&gt; danach'),
      'Hilfe&lt;<a href="https://aka.ms/x?a=1&amp;b=2">'
      'https://aka.ms/x?a=1&amp;b=2</a>&gt; danach',
    );
  });

  test('leaves existing links, hidden text and markup alone', () {
    const html =
        '<style>a{background:url(https://example.org/bg.png)}</style>'
        '<a href="https://example.org/a">https://example.org/a</a>'
        '<img src="https://example.org/logo.png" alt="https://example.org">';
    expect(linkifyMailText(html), html);
    expect(linkifyMailText('Kein Link hier'), 'Kein Link hier');
  });

  test('links text after a closed link', () {
    expect(
      linkifyMailText('<a href="https://a.example">A</a> https://b.example'),
      '<a href="https://a.example">A</a> '
      '<a href="https://b.example">https://b.example</a>',
    );
  });
}
