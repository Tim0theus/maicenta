import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/parser.dart' show parseFragment;
import 'package:maicenta/features/mail/safe_message_html.dart';

// Shape of Google's account security alert after the Rust sanitizer: a card
// in a table limited by max-width and min-width, between two 8px spacers.
const googleSecurityAlert = '''
<table width="100%" height="100%" style="min-width:348px" border="0" cellspacing="0" cellpadding="0">
<tbody><tr height="32" style="height:32px"><td></td></tr>
<tr align="center"><td>
<table border="0" cellspacing="0" cellpadding="0" style="padding-bottom:20px;max-width:516px;min-width:220px">
<tbody><tr><td width="8" style="width:8px"></td>
<td><div style="border-style:solid;border-width:thin;border-color:#dadce0;padding:40px 20px" align="center">
<img src="maicenta-blocked-image:https%3A%2F%2Fwww.gstatic.com%2Fimages%2Fbranding%2Fgooglelogo%2F2x%2Fgooglelogo_color_74x24dp.png" width="74" height="24" style="margin-bottom:16px" alt="Google">
<div style="font-family:Roboto,Helvetica,Arial,sans-serif;border-bottom:thin solid #dadce0;line-height:32px;padding-bottom:24px;text-align:center;word-break:break-word">
<div style="font-size:24px">Sie haben Maicenta Zugriff auf einige Ihrer Google-Kontodaten gewährt</div>
</div>
<div style="font-size:14px;line-height:20px;padding-top:20px;text-align:left">Wenn Sie Maicenta keinen Zugriff gewährt haben, sollten Sie diese Aktivität überprüfen und Ihr Konto schützen.</div>
</div></td>
<td width="8" style="width:8px"></td></tr></tbody></table></td></tr>
<tr height="32" style="height:32px"><td></td></tr></tbody></table>
''';

Future<double> headingWidth(WidgetTester tester, double paneWidth) async {
  tester.view.physicalSize = const Size(1200, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: SizedBox(
            width: paneWidth,
            child: HtmlWidget(
              relaxMailTableSizing(googleSecurityAlert),
              factoryBuilder: () =>
                  SafeMailWidgetFactory(allowRemoteImages: () => false),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return tester
      .getSize(
        find
            .textContaining('Sie haben Maicenta Zugriff', findRichText: true)
            .first,
      )
      .width;
}

void main() {
  testWidgets('a mail card in a limited table keeps its readable width', (
    tester,
  ) async {
    // Unchanged, the heading was squeezed to about 33 px, one letter a line.
    // The card is 516 px at most; its padding leaves 476 px for the text.
    expect(await headingWidth(tester, 800), 476);
  });

  testWidgets('a limited mail table still fits a narrow pane', (tester) async {
    expect(await headingWidth(tester, 360), 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('text between fixed spacer cells takes the remaining width', (
    tester,
  ) async {
    // Shape of an IONOS invoice: a 640 px card whose text sits between two
    // 20 px spacer cells. The renderer used to split the row into thirds,
    // so the text got 209 px and wrapped after every word.
    const spacer =
        '<td width="20" style="min-width:20px;width:20px;line-height:1px;'
        'font-size:0px"><img src="maicenta-blocked-image:https%3A%2F%2F'
        'example.org%2Fspacer.png" width="20" height="1" '
        'style="display:block;width:20px;height:1px" alt=" "></td>';
    const invoice =
        '<table width="640" style="width:640px"><tbody><tr>'
        '<td width="640" style="min-width:640px;width:640px">'
        '<table role="presentation" width="100%" '
        'style="width:100%;border-spacing:0"><tbody><tr valign="top">'
        '$spacer<td align="left"><p>Hallo Anna, Ihre aktuelle Rechnung liegt '
        'jetzt in Ihrem Kundenkonto bereit.</p></td>$spacer'
        '</tr></tbody></table></td></tr></tbody></table>';
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 900,
              child: HtmlWidget(
                relaxMailTableSizing(invoice),
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.getRect(
      find.textContaining('Hallo Anna', findRichText: true).first,
    );
    expect(text.left, lessThan(40), reason: 'the left spacer stays narrow');
    expect(text.width, greaterThan(560));
  });

  testWidgets('a column whose minimum exceeds its maximum takes the minimum', (
    tester,
  ) async {
    // Shape of an Unlayer newsletter: a 500 px column whose cell is styled
    // `max-width:320px;min-width:500px`. Browsers let the minimum win; the
    // renderer used to take the maximum and squeezed the mail to 320 px.
    const newsletter = '''
<div style="margin:0 auto;min-width:320px;max-width:500px">
<div style="border-collapse:collapse;display:table;width:100%">
<div style="max-width:320px;min-width:500px;display:table-cell;vertical-align:top">
<div style="font-size:14px">Am Freitag spielt die Band im Club, die Tickets gibt es an der Abendkasse und online.</div>
</div></div></div>
''';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 1200,
              child: HtmlWidget(
                relaxMailTableSizing(newsletter),
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.getRect(
      find.textContaining('Am Freitag', findRichText: true).first,
    );
    expect(text.width, 500);
  });

  test('a minimum width above the maximum replaces the maximum', () {
    expect(
      relaxMailTableSizing(
        '<div style="max-width:320px;min-width:500px;display:table-cell">',
      ),
      '<div style="min-width:500px;display:table-cell">',
    );
    const untouched = '<div style="max-width:500px;min-width:320px">';
    expect(relaxMailTableSizing(untouched), untouched);
  });

  test('spacer cells keep the width of their attribute', () {
    String fixed(String cell) =>
        fixSpacerCellWidths('<table><tr>$cell<td>Text</td></tr></table>');
    expect(
      fixed('<td width="22">&nbsp;</td>'),
      contains('<td width="22" style="width:22px">'),
    );
    expect(
      fixed('<td width="20" style="line-height:1px"><img width="22"></td>'),
      contains('style="line-height:1px;width:22px"'),
      reason: 'a wider image widens the cell, as in a browser',
    );
    expect(
      fixed('<td width="50"><img width="32" style="width:32px"></td>'),
      contains('style="width:50px"'),
    );
    for (final untouched in [
      '<td width="22">Text</td>',
      '<td width="22"><img src="x"></td>',
      '<td width="22" style="width:30px"></td>',
      '<td width="50%"></td>',
      '<td width="22"><table><tr><td></td></tr></table></td>',
    ]) {
      final html = '<table><tr>$untouched<td>Text</td></tr></table>';
      expect(fixSpacerCellWidths(html), html, reason: untouched);
    }
  });

  testWidgets('text between spacer cells of a limited card keeps its width', (
    tester,
  ) async {
    // Shape of Google's review replies: a card limited to 480 px holds the
    // text between two `<td width="22">` spacers. The renderer measured the
    // spacers at the full width and squeezed the text into a strip.
    const card = '''
<table width="100%"><tr><td align="center">
<table width="480" align="center" style="max-width:480px;width:100%"><tr><td>
<table width="100%"><tr>
<td width="22">&nbsp;</td>
<td><p>Vielen Dank für Ihre Rezension bei Google, das Restaurant hat geantwortet.</p></td>
<td width="22">&nbsp;</td>
</tr></table>
</td></tr></table>
</td></tr></table>
''';
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 900,
              child: HtmlWidget(
                relaxMailTableSizing(card),
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.getRect(
      find.textContaining('Vielen Dank', findRichText: true).first,
    );
    expect(text.width, greaterThan(400));
  });

  test('table cells stay cells unless they are hidden', () {
    expect(
      relaxMailTableSizing(
        '<td width="600" style="vertical-align:top;display:block;max-width:600px">',
      ),
      '<td width="600" style="vertical-align:top;max-width:600px">',
    );
    expect(
      relaxMailTableSizing('<TH style="DISPLAY: inline-block">'),
      '<TH style="">',
    );
    const untouched =
        '<td style="display:none">x</td><tr style="display:block"><div style="display:block">';
    expect(relaxMailTableSizing(untouched), untouched);
  });

  testWidgets('a content cell displayed as a block keeps its text', (
    tester,
  ) async {
    // Shape of Alertmanager's mail template: the content sits in the middle
    // cell, which is styled `display:block`. The renderer left that cell
    // out of the table and the mail showed nothing.
    const alert = '''
<table width="100%" bgcolor="#f6f6f6"><tbody><tr>
<td valign="top"></td>
<td width="600" valign="top" style="vertical-align:top;display:block;max-width:600px;margin:0 auto">
<div style="max-width:600px;margin:0 auto;display:block;padding:20px">
<table width="100%" cellpadding="0" cellspacing="0" bgcolor="#fff"><tbody>
<tr><td align="center" bgcolor="#E6522C" style="padding:20px">1 alert for</td></tr>
<tr><td style="padding:30px"><strong>[1] Firing</strong><br>alertname = EtcdHighCommitLatency</td></tr>
</tbody></table></div></td>
<td valign="top"></td>
</tr></tbody></table>
''';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: 900,
              child: HtmlWidget(
                relaxMailTableSizing(alert),
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = find.textContaining(
      'EtcdHighCommitLatency',
      findRichText: true,
    );
    expect(text, findsOneWidget);
    expect(tester.getSize(text).width, greaterThan(200));
  });

  test('recognizes tables whose own cells have pixel widths', () {
    bool fixed(String html) =>
        tableHasFixedWidthCells(parseFragment(html).children.first);
    expect(
      fixed('<table><tr><td width="20"></td><td>x</td></tr></table>'),
      isTrue,
    );
    expect(
      fixed(
        '<table><tbody><tr><td style="color:red;width: 8px"></td></tr></tbody></table>',
      ),
      isTrue,
    );
    expect(
      fixed('<table><tr><td width="50%">a</td><td>b</td></tr></table>'),
      isFalse,
    );
    expect(
      fixed('<table><tr><td style="min-width:20px">a</td></tr></table>'),
      isFalse,
    );
    expect(
      fixed(
        '<table><tr><td><table><tr><td width="20"></td></tr></table></td></tr></table>',
      ),
      isFalse,
      reason: 'cells of nested tables belong to those tables',
    );
  });

  darkModeTests();

  test('only the size limits of tables change', () {
    expect(
      relaxMailTableSizing(
        '<table style="padding-bottom:20px;max-width:516px;min-width:220px">',
      ),
      '<table style="padding-bottom:20px;max-width:516px;min-width:0px">',
    );
    expect(
      relaxMailTableSizing('<table width="100%" style="min-width:348px">'),
      '<table width="100%" style="">',
    );
    const untouched =
        '<table style="width:600px"><tr><td style="min-width:20px">x</td></tr></table>';
    expect(relaxMailTableSizing(untouched), untouched);
  });
}

void darkModeTests() {
  test('mails with their own colors are recognized', () {
    expect(mailSetsOwnColors(googleSecurityAlert), isFalse);
    expect(
      mailSetsOwnColors('<div style="font-size:14px;color:rgba(0,0,0,0.87)">x'),
      isTrue,
    );
    expect(mailSetsOwnColors('<td bgcolor="#ffffff">x</td>'), isTrue);
    expect(mailSetsOwnColors('<p>Hallo</p>'), isFalse);
    expect(mailSetsOwnColors('<div style="border-color:#dadce0">x'), isFalse);
  });

  test('a dark background removes only the sender colors', () {
    expect(
      withoutMailColors(
        '<td bgcolor="#fff" width="8" style="color:#000;padding:4px;background-color:#eee">x</td>',
      ),
      '<td width="8" style="padding:4px">x</td>',
    );
  });

  test('the light background follows theme, mail and choice', () {
    const styled = '<p style="color:#000">x</p>';
    expect(showMailOnLightBackground(darkTheme: false, html: styled), isTrue);
    expect(showMailOnLightBackground(darkTheme: true, html: styled), isTrue);
    expect(
      showMailOnLightBackground(darkTheme: true, html: '<p>x</p>'),
      isFalse,
    );
    expect(
      showMailOnLightBackground(darkTheme: true, html: styled, choice: false),
      isFalse,
    );
  });

  testWidgets('sun and moon switch a mail between light and dark', (
    tester,
  ) async {
    var light = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(brightness: Brightness.dark),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                MailBodyAppearanceToggle(
                  light: light,
                  onChanged: (value) => setState(() => light = value),
                ),
                MailBodySurface(
                  light: light,
                  padding: EdgeInsets.zero,
                  child: const Text('Inhalt'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('mail-body-light-surface')), findsOneWidget);
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.byKey(const Key('mail-body-appearance-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('mail-body-light-surface')), findsNothing);
    expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);
  });

  testWidgets('measuring an inline image keeps the layout intact on resize', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // An embedded (cid) image inline with text, as in signatures.
    const html =
        '<p>Text <img src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAEElEQVR4nGP4z8AARAwQCgAf7gP9i18U1AAAAABJRU5ErkJggg==" '
        'width="64" height="64"> mehr</p>';
    Future<void> pumpAt(double width) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HtmlWidget(
                html,
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump();
    }

    await pumpAt(1000);
    final paragraph = tester
        .renderObjectList<RenderParagraph>(find.byType(RichText))
        .firstWhere((paragraph) => paragraph.childCount > 0);
    // Tables measure the baseline of their cells like this before laying
    // them out; the image used to throw here and break the next layout.
    expect(
      paragraph.getDryBaseline(
        const BoxConstraints(maxWidth: 300),
        TextBaseline.alphabetic,
      ),
      isNotNull,
    );

    await pumpAt(600);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(RawImage)), const Size(64, 64));
  });

  testWidgets('measuring a linked table keeps the layout intact', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // A button built from a table inside a link, as in newsletters.
    const html =
        '<a href="https://example.org"><table><tr><td>Button</td></tr>'
        '</table></a>';
    Future<void> pumpAt(double width) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HtmlWidget(
                html,
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpAt(1000);
    final link = tester.renderObject<RenderBox>(find.byType(MeasuredBaseline));
    // Tables ask their cells like this; the link used to throw here and
    // break every later layout of the mail.
    link.getDryBaseline(
      const BoxConstraints(maxWidth: 300),
      TextBaseline.alphabetic,
    );

    await pumpAt(600);
    expect(tester.takeException(), isNull);
    expect(find.text('Button', findRichText: true), findsOneWidget);
  });

  group('deeply nested tables', () {
    String wrapped(int depth, String inner) {
      var html = inner;
      for (var level = 0; level < depth; level++) {
        html =
            '<table width="100%" bgcolor="#eeeeee" cellpadding="4">'
            '<tr><td align="center">$html</td></tr></table>';
      }
      return html;
    }

    String columns(int depth, String inner) {
      var html = inner;
      for (var level = 0; level < depth; level++) {
        html = '<table><tr><td>Spalte $level</td><td>$html</td></tr></table>';
      }
      return html;
    }

    test('stay tables up to the limit', () {
      final html = wrapped(deepestMailTable, 'Kern');
      expect(flattenDeepMailTables(html), html);
    });

    test('of one column become blocks from the limit on', () {
      final flattened = flattenDeepMailTables(
        wrapped(deepestMailTable + 2, 'Kern'),
      );
      expect('<table'.allMatches(flattened), hasLength(deepestMailTable));
      // Size, colors, alignment and cell padding carry over.
      expect(
        flattened,
        contains(
          '<div style="width:100%;background-color:#eeeeee">'
          '<div style="text-align:center;padding:4px">'
          '<div style="width:100%;background-color:#eeeeee">',
        ),
      );
      expect(flattened, contains('Kern'));
    });

    test('with several columns keep their rows until far deeper', () {
      final html = columns(deepestMailTableWithColumns, 'Kern');
      expect(flattenDeepMailTables(html), html);

      final deeper = flattenDeepMailTables(
        columns(deepestMailTableWithColumns + 2, 'Kern'),
      );
      expect(
        '<table'.allMatches(deeper),
        hasLength(deepestMailTableWithColumns),
      );
      expect(deeper, contains('<div><div>Spalte 1</div><div>'));
    });

    testWidgets('render quickly at thirty levels', (tester) async {
      tester.view.physicalSize = const Size(1000, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Each level used to about double the layout work: twenty levels took
      // minutes and froze the app.
      final watch = Stopwatch()..start();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: HtmlWidget(
                relaxMailTableSizing(
                  columns(10, wrapped(10, columns(10, 'Kern'))),
                ),
                factoryBuilder: () =>
                    SafeMailWidgetFactory(allowRemoteImages: () => false),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Kern', findRichText: true), findsOneWidget);
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    });
  });
}
