/// Date and time formatting shared by the calendar, task, and contact
/// modules in the language the app shows, plus text fields that accept typed
/// dates and times and offer the Material pickers as a shortcut.
///
/// German uses `27.07.2026` and `Montag, 27. Juli 2026`; English keeps the
/// same day-month-year order with slashes (`27/07/2026`,
/// `Monday, 27 July 2026`). Times use the 24-hour clock in both languages,
/// and weeks start on Monday.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import 'floating_windows.dart';

/// Weekday names, Monday first, in the current language.
List<String> get weekdayNames {
  final l10n = appL10n;
  return [
    l10n.datesMonday,
    l10n.datesTuesday,
    l10n.datesWednesday,
    l10n.datesThursday,
    l10n.datesFriday,
    l10n.datesSaturday,
    l10n.datesSunday,
  ];
}

/// Short weekday names (`Mo`, `Mon`), Monday first, in the current
/// language.
List<String> get weekdayShortNames {
  final l10n = appL10n;
  return [
    l10n.datesMondayShort,
    l10n.datesTuesdayShort,
    l10n.datesWednesdayShort,
    l10n.datesThursdayShort,
    l10n.datesFridayShort,
    l10n.datesSaturdayShort,
    l10n.datesSundayShort,
  ];
}

/// Month names, January first, in the current language.
List<String> get monthNames {
  final l10n = appL10n;
  return [
    l10n.datesJanuary,
    l10n.datesFebruary,
    l10n.datesMarch,
    l10n.datesApril,
    l10n.datesMay,
    l10n.datesJune,
    l10n.datesJuly,
    l10n.datesAugust,
    l10n.datesSeptember,
    l10n.datesOctober,
    l10n.datesNovember,
    l10n.datesDecember,
  ];
}

/// Name of the month of `value` in the current language.
String monthName(DateTime value) => monthNames[value.month - 1];

/// Name of the weekday of `value` in the current language.
String weekdayName(DateTime value) => weekdayNames[value.weekday - 1];

String _two(int value) => value.toString().padLeft(2, '0');

/// Midnight of the given day in local time.
DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// The same wall-clock time `days` calendar days later (earlier when
/// negative). Unlike adding a `Duration`, this keeps the time of day when
/// a daylight saving change lies in between.
DateTime addDays(DateTime value, int days) => DateTime(
  value.year,
  value.month,
  value.day + days,
  value.hour,
  value.minute,
  value.second,
  value.millisecond,
  value.microsecond,
);

/// Monday of the week that contains `value`, at midnight.
DateTime startOfWeek(DateTime value) =>
    addDays(dateOnly(value), 1 - value.weekday);

bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// `27.07.2026` (German) or `27/07/2026` (English).
String formatDate(DateTime value) =>
    appL10n.datesShortDate(_two(value.day), _two(value.month), '${value.year}');

/// `09:30`
String formatClock(DateTime value) =>
    '${_two(value.hour)}:${_two(value.minute)}';

/// `27.07.2026 09:30`
String formatDateTime(DateTime value) =>
    appL10n.datesDateTime(formatDate(value), formatClock(value));

/// `Montag, 27. Juli 2026` or `Monday, 27 July 2026`
String formatLongDate(DateTime value) => appL10n.datesLongDate(
  weekdayName(value),
  '${value.day}',
  monthName(value),
  '${value.year}',
);

/// `27. Juli 2026` or `27 July 2026`
String formatMediumDate(DateTime value) =>
    appL10n.datesMediumDate('${value.day}', monthName(value), '${value.year}');

/// `Juli 2026` or `July 2026`
String formatMonthYear(DateTime value) =>
    appL10n.datesMonthYear(monthName(value), '${value.year}');

/// `Heute`, `Morgen`, `Gestern`, or a short date.
String relativeDayLabel(DateTime value, {DateTime? now}) {
  final today = dateOnly(now ?? DateTime.now());
  final difference = dateOnly(value).difference(today).inDays;
  if (difference == 0) return appL10n.datesToday;
  if (difference == 1) return appL10n.datesTomorrow;
  if (difference == -1) return appL10n.datesYesterday;
  return formatDate(value);
}

/// Parses a typed date as day, month, and year separated by dots
/// (`27.07.2026`, `d.M.yyyy`) or slashes (`27/07/2026`), the forms the
/// German and English interface show; returns null for anything else.
DateTime? parseGermanDate(String input) {
  final match = RegExp(
    r'^\s*(\d{1,2})([./])(\d{1,2})\2(\d{4})\s*$',
  ).firstMatch(input);
  if (match == null) return null;
  final day = int.parse(match.group(1)!);
  final month = int.parse(match.group(3)!);
  final year = int.parse(match.group(4)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final parsed = DateTime(year, month, day);
  if (parsed.month != month || parsed.day != day) return null;
  return parsed;
}

/// Parses `H:mm` or `HH:mm`; returns null for anything else.
TimeOfDay? parseClock(String input) {
  final match = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*$').firstMatch(input);
  if (match == null) return null;
  final hour = int.parse(match.group(1)!);
  final minute = int.parse(match.group(2)!);
  if (hour > 23 || minute > 59) return null;
  return TimeOfDay(hour: hour, minute: minute);
}

/// Parses an ISO calendar date (`YYYY-MM-DD`) as a local midnight.
DateTime? parseIsoDate(String? input) {
  if (input == null) return null;
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(input);
  if (match == null) return null;
  return DateTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
    int.parse(match.group(3)!),
  );
}

/// Formats a calendar date as `YYYY-MM-DD`.
String formatIsoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${_two(value.month)}-${_two(value.day)}';

DateTime combine(DateTime day, TimeOfDay time) =>
    DateTime(day.year, day.month, day.day, time.hour, time.minute);

/// Text field for a date in the form the current language shows
/// (`dd.MM.yyyy` or `dd/MM/yyyy`) with a calendar picker.
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.required = false,
    this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final bool required;
  final VoidCallback? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextFormField(
      key: fieldKey,
      controller: controller,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: label,
        hintText: l10n.datesDateHint,
        suffixIcon: IconButton(
          tooltip: l10n.datesPickDate,
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          onPressed: enabled
              ? () async {
                  final initial =
                      parseGermanDate(controller.text) ?? DateTime.now();
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: initial,
                    firstDate: DateTime(1900),
                    lastDate: DateTime(2100),
                  );
                  if (picked == null) return;
                  controller.text = formatDate(picked);
                  onChanged?.call();
                }
              : null,
        ),
      ),
      onChanged: (_) => onChanged?.call(),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) {
          return required ? l10n.datesDateRequired : null;
        }
        return parseGermanDate(text) == null ? l10n.datesDateFormatError : null;
      },
    );
  }
}

/// Text field for a time in `HH:mm` form with a clock picker.
class TimeField extends StatelessWidget {
  const TimeField({
    super.key,
    required this.controller,
    required this.label,
    this.enabled = true,
    this.required = false,
    this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String label;
  final bool enabled;
  final bool required;
  final VoidCallback? onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return TextFormField(
      key: fieldKey,
      controller: controller,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: label,
        hintText: l10n.datesTimeHint,
        suffixIcon: IconButton(
          tooltip: l10n.datesPickTime,
          icon: const Icon(Icons.schedule_outlined, size: 18),
          onPressed: enabled
              ? () async {
                  final initial =
                      parseClock(controller.text) ??
                      const TimeOfDay(hour: 9, minute: 0);
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: initial,
                  );
                  if (picked == null) return;
                  controller.text =
                      '${_two(picked.hour)}:${_two(picked.minute)}';
                  onChanged?.call();
                }
              : null,
        ),
      ),
      onChanged: (_) => onChanged?.call(),
      validator: (value) {
        final text = value?.trim() ?? '';
        if (text.isEmpty) {
          return required ? l10n.datesTimeRequired : null;
        }
        return parseClock(text) == null ? l10n.datesTimeFormatError : null;
      },
    );
  }
}

/// Standard frame for the item editors: a wide, scrollable dialog with a
/// title row, optional leading actions (such as delete) on the left, and
/// the confirming actions on the right.
class EditorDialog extends StatelessWidget {
  const EditorDialog({
    super.key,
    required this.title,
    required this.icon,
    required this.children,
    required this.actions,
    this.leading = const [],
    this.headerActions = const [],
    this.width = 620,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;
  final List<Widget> actions;
  final List<Widget> leading;

  /// Buttons at the right end of the title row, such as joining a meeting.
  final List<Widget> headerActions;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (FloatingWindowScope.maybeOf(context) != null) return _inWindow(context);
    return AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
      title: Row(
        children: [
          Icon(icon, size: 22, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(title)),
          ...headerActions,
        ],
      ),
      content: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _actionRow(),
          ],
        ),
      ),
    );
  }

  // Leading actions sit left, confirming actions right; when the row is
  // too narrow the confirming actions wrap to a new line.
  Widget _actionRow() => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    runSpacing: 8,
    children: [
      Wrap(spacing: 4, children: leading),
      Wrap(spacing: 8, children: actions),
    ],
  );

  /// The editor inside a floating window, whose title bar shows the title:
  /// the fields scroll and the actions stay at the bottom.
  Widget _inWindow(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (headerActions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: headerActions,
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
            child: _actionRow(),
          ),
        ),
      ],
    );
  }
}
