import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/calendar/event_editor.dart';
import 'package:maicenta/features/calendar/meeting_links.dart';
import 'package:maicenta/features/workspace/workspace_items.dart';
import 'package:maicenta/l10n/app_localizations.dart';

const teamsInvitation = '''
Terminart: PKV-Beratung
Im PKV-System oeffnen<https://pkv.example.org/kunden/6104a59f>
________________________________
Microsoft Teams-Besprechung
Teilnehmen: https://teams.microsoft.com/meet/369646857357244?p=XE28KCOFrc1hkmAi8w
Besprechungs-ID: 369 646 857 357 244
Benötigen Sie Hilfe?<https://aka.ms/JoinTeamsMeeting?omkt=de-DE> | Systemreferenz<https://teams.microsoft.com/l/meetup-join/19%3ameeting_ZjkwZTZm%40thread.v2/0?context=%7b%7d>
Für Organisatoren: Besprechungsoptionen<https://teams.microsoft.com/meetingOptions/?organizerId=1a1e07a1>''';

void main() {
  test('finds the join link of a Teams invitation', () {
    expect(
      findMeetingLink(
        location: 'Microsoft Teams-Besprechung',
        description: teamsInvitation,
      ),
      const MeetingLink(
        MeetingService.teams,
        'https://teams.microsoft.com/meet/369646857357244?p=XE28KCOFrc1hkmAi8w',
      ),
    );
  });

  test('recognizes the join links of common meeting services', () {
    expect(
      meetingServiceOf(
        'https://teams.microsoft.com/l/meetup-join/19%3ameeting_x%40thread.v2/0',
      ),
      MeetingService.teams,
    );
    expect(
      meetingServiceOf('https://us02web.zoom.us/j/81234567890?pwd=abc'),
      MeetingService.zoom,
    );
    expect(
      meetingServiceOf('https://meet.google.com/abc-defg-hij'),
      MeetingService.googleMeet,
    );
    expect(
      meetingServiceOf('https://acme.webex.com/meet/jane.doe'),
      MeetingService.webex,
    );
    expect(
      meetingServiceOf('https://meet.goto.com/123456789'),
      MeetingService.goTo,
    );
    for (final other in [
      'https://aka.ms/JoinTeamsMeeting?omkt=de-DE',
      'https://teams.microsoft.com/meetingOptions/?organizerId=1',
      'https://zoom.us/pricing',
      'https://meet.google.com/',
      'https://pkv.example.org/kunden/1',
    ]) {
      expect(meetingServiceOf(other), isNull, reason: other);
    }
  });

  test('prefers a join link in the location and ignores plain text', () {
    expect(
      findMeetingLink(
        location: 'https://meet.google.com/abc-defg-hij',
        description: teamsInvitation,
      )?.service,
      MeetingService.googleMeet,
    );
    expect(
      findMeetingLink(location: 'Hamburg', description: 'Büro, 3. Stock'),
      isNull,
    );
  });

  Future<void> openEditor(
    WidgetTester tester, {
    required String? description,
    Size size = const Size(1600, 1000),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final event = LocalCalendarItem(
      id: 'event-1',
      title: 'PKV-Beratung',
      startsAt: DateTime(2026, 12, 14, 11),
      endsAt: DateTime(2026, 12, 14, 12),
      location: 'Microsoft Teams-Besprechung',
      description: description,
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('de'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showEventEditor(context, event: event),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('joins an online meeting from the wide event window', (
    tester,
  ) async {
    final opened = <String>[];
    final original = openMeetingLink;
    openMeetingLink = (url) async {
      opened.add(url);
      return true;
    };
    addTearDown(() => openMeetingLink = original);

    await openEditor(tester, description: teamsInvitation);

    final dialog = tester.getSize(find.byType(AlertDialog));
    expect(dialog.width, greaterThan(eventEditorWideLayout));
    // Start and end share a row in the wide window.
    expect(
      tester.getTopLeft(find.byKey(const Key('event-end-date'))).dy,
      tester.getTopLeft(find.byKey(const Key('event-start-date'))).dy,
    );

    final join = find.byKey(const Key('event-join-meeting'));
    expect(join, findsOneWidget);
    expect(find.text('Teilnehmen'), findsOneWidget);
    await tester.tap(find.text('Teilnehmen'));
    await tester.pump();
    expect(opened, [
      'https://teams.microsoft.com/meet/369646857357244?p=XE28KCOFrc1hkmAi8w',
    ]);
  });

  testWidgets('shows no join button without a meeting link', (tester) async {
    await openEditor(
      tester,
      description: 'Rückruf vereinbaren',
      size: const Size(800, 900),
    );

    expect(find.byKey(const Key('event-join-meeting')), findsNothing);
    // Narrow windows keep the stacked layout.
    expect(
      tester.getTopLeft(find.byKey(const Key('event-end-date'))).dy,
      greaterThan(
        tester.getTopLeft(find.byKey(const Key('event-start-date'))).dy,
      ),
    );
  });
}
