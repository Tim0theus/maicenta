import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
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
}
