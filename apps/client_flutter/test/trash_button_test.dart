import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/app_theme.dart';
import 'package:maicenta/features/mail/trash_button.dart';

void main() {
  Future<void> pumpButton(WidgetTester tester, VoidCallback onTap) {
    return tester.pumpWidget(
      MaterialApp(
        theme: buildMaicentaTheme(Brightness.light),
        home: Scaffold(
          body: Center(
            child: TrashButton(tooltip: 'In den Papierkorb', onTap: onTap),
          ),
        ),
      ),
    );
  }

  Icon trashIcon(WidgetTester tester) =>
      tester.widget<Icon>(find.byKey(const Key('trash-button-icon')));

  testWidgets('is red and fills, grows and wiggles on hover', (tester) async {
    await pumpButton(tester, () {});

    expect(trashIcon(tester).icon, Icons.delete_outline);
    expect(trashIcon(tester).color, MaicentaPalette.light.danger);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(TrashButton)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(trashIcon(tester).icon, Icons.delete);
    final rotation = tester.widget<RotationTransition>(
      find.descendant(
        of: find.byType(TrashButton),
        matching: find.byType(RotationTransition),
      ),
    );
    expect(rotation.turns.value, isNot(0));

    await tester.pumpAndSettle();
    expect(rotation.turns.value, 0);
    expect(
      tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale,
      greaterThan(1),
    );

    await mouse.moveTo(const Offset(1, 1));
    await tester.pumpAndSettle();
    expect(trashIcon(tester).icon, Icons.delete_outline);
    expect(tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale, 1);
  });

  testWidgets('moves the mail on tap', (tester) async {
    var taps = 0;
    await pumpButton(tester, () => taps++);
    await tester.tap(find.byType(TrashButton));
    expect(taps, 1);
  });
}
