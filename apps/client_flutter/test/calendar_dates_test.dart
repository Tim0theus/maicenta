import 'package:flutter_test/flutter_test.dart';
import 'package:maicenta/features/calendar/calendar_workspace.dart';
import 'package:maicenta/features/calendar/recurrence.dart';
import 'package:maicenta/features/workspace/german_dates.dart';
import 'package:maicenta/features/workspace/workspace_items.dart';

// These dates straddle the daylight saving changes of central Europe. CI
// runs the tests in Europe/Berlin so the changes actually happen; in a zone
// without them the tests still hold.
void main() {
  LocalCalendarItem series(
    DateTime start,
    Recurrence rule, {
    Duration length = const Duration(hours: 1),
  }) => LocalCalendarItem(
    id: 'series',
    title: 'Series',
    startsAt: start,
    endsAt: start.add(length),
    recurrence: rule,
  );

  test('a weekly series begun in summer keeps its weekday in winter', () {
    // Thursday, 22 September 2022, during summer time.
    final dance = series(
      DateTime(2022, 9, 22, 20, 30),
      const Recurrence(frequency: RecurrenceFrequency.weekly, weekdays: [4]),
    );
    final week = expandEvents(
      [dance],
      DateTime(2026, 12, 7),
      DateTime(2026, 12, 14),
    );
    expect(week.map((occurrence) => occurrence.startsAt), [
      DateTime(2026, 12, 10, 20, 30),
    ]);
  });

  test('a daily series keeps its time across the clock change', () {
    final standup = series(
      DateTime(2026, 10, 20, 9),
      const Recurrence(frequency: RecurrenceFrequency.daily),
    );
    final days = expandEvents(
      [standup],
      DateTime(2026, 10, 24),
      DateTime(2026, 10, 28),
    );
    expect(days.map((occurrence) => occurrence.startsAt), [
      DateTime(2026, 10, 24, 9),
      DateTime(2026, 10, 25, 9),
      DateTime(2026, 10, 26, 9),
      DateTime(2026, 10, 27, 9),
    ]);
  });

  test('calendar pages list each day once around the clock change', () {
    final october = visibleDays(CalendarView.month, DateTime(2026, 10, 15));
    expect(october.toSet(), hasLength(42));
    expect(october.every((day) => day.hour == 0), isTrue);
    expect(october.first, DateTime(2026, 9, 28));
    expect(october.last, DateTime(2026, 11, 8));

    final week = visibleDays(CalendarView.week, DateTime(2027, 3, 31));
    expect(week.first, DateTime(2027, 3, 29));
    expect(week.last, DateTime(2027, 4, 4));
  });

  test('the next week follows the week of a clock change', () {
    // The week of 19 October ends with the change on Sunday, 25 October.
    final next = shiftFocus(CalendarView.week, DateTime(2026, 10, 19), 1);
    expect(startOfWeek(next), DateTime(2026, 10, 26));
    final back = shiftFocus(CalendarView.week, DateTime(2026, 10, 26), -1);
    expect(startOfWeek(back), DateTime(2026, 10, 19));
  });

  test('days are counted on the calendar, not in hours', () {
    expect(
      addDays(DateTime(2026, 10, 24, 23, 30), 1),
      DateTime(2026, 10, 25, 23, 30),
    );
    expect(addDays(DateTime(2027, 3, 29), -1), DateTime(2027, 3, 28));
    expect(startOfWeek(DateTime(2026, 10, 25, 22)), DateTime(2026, 10, 19));
  });
}
