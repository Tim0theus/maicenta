import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/mail/mail_links.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('moving quickly between links shows the current target', (
    tester,
  ) async {
    final hovered = ValueNotifier<String?>(null);
    addTearDown(hovered.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: LinkTargetBar(hoveredLink: hovered)),
      ),
    );
    for (final url in [
      'https://example.org/a',
      null,
      'https://example.org/b',
      null,
      'https://example.org/c',
    ]) {
      hovered.value = url;
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.takeException(), isNull);
    }
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mail-link-target')), findsOneWidget);
    expect(find.text('https://example.org/c'), findsOneWidget);
  });
}
