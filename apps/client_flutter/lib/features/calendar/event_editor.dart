import 'package:flutter/material.dart';

import '../../l10n/l10n.dart';
import '../workspace/german_dates.dart';
import '../workspace/workspace_items.dart';
import 'recurrence.dart';
import '../workspace/motion.dart';

/// What the user decided in an item editor.
enum EditorAction { save, delete }

class EventEditorResult {
  const EventEditorResult(this.action, this.event);

  final EditorAction action;
  final LocalCalendarItem event;
}

/// Opens the appointment window for a new or existing event.
///
/// `initialStart` seeds a new event; it is rounded up to the next half hour
/// unless `initialAllDay` is set. `occurrenceDate` names the occurrence of
/// a recurring event the user opened, so a single occurrence can be
/// removed. `calendars` lists the synchronized calendars the event may be
/// stored in besides the local one.
Future<EventEditorResult?> showEventEditor(
  BuildContext context, {
  LocalCalendarItem? event,
  DateTime? initialStart,
  bool initialAllDay = false,
  DateTime? occurrenceDate,
  List<WorkspaceCollection> calendars = const [],
  String? initialCollectionId,
}) {
  return showMaicentaDialog<EventEditorResult>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => _EventEditor(
      event: event,
      initialStart: initialStart,
      initialAllDay: initialAllDay,
      occurrenceDate: occurrenceDate,
      calendars: calendars,
      initialCollectionId: initialCollectionId,
    ),
  );
}

DateTime _nextHalfHour(DateTime value) {
  final minute = value.minute < 30 ? 30 : 60;
  return DateTime(value.year, value.month, value.day, value.hour, minute);
}

/// Repetition choices offered in the window.
enum _RepeatChoice {
  none,
  daily,
  weekly,
  monthly,
  yearly;

  String label(AppLocalizations l10n) => switch (this) {
    none => l10n.recurrenceNone,
    daily => l10n.recurrenceDaily,
    weekly => l10n.recurrenceWeekly,
    monthly => l10n.recurrenceMonthly,
    yearly => l10n.recurrenceYearly,
  };

  RecurrenceFrequency? get frequency => switch (this) {
    _RepeatChoice.none => null,
    _RepeatChoice.daily => RecurrenceFrequency.daily,
    _RepeatChoice.weekly => RecurrenceFrequency.weekly,
    _RepeatChoice.monthly => RecurrenceFrequency.monthly,
    _RepeatChoice.yearly => RecurrenceFrequency.yearly,
  };

  static _RepeatChoice of(RecurrenceFrequency? frequency) =>
      switch (frequency) {
        null => _RepeatChoice.none,
        RecurrenceFrequency.daily => _RepeatChoice.daily,
        RecurrenceFrequency.weekly => _RepeatChoice.weekly,
        RecurrenceFrequency.monthly => _RepeatChoice.monthly,
        RecurrenceFrequency.yearly => _RepeatChoice.yearly,
      };
}

enum _EndChoice {
  never,
  onDate,
  afterCount;

  String label(AppLocalizations l10n) => switch (this) {
    never => l10n.eventRepeatEndNever,
    onDate => l10n.eventRepeatEndOnDate,
    afterCount => l10n.eventRepeatEndAfterCount,
  };
}

class _EventEditor extends StatefulWidget {
  const _EventEditor({
    required this.event,
    required this.initialStart,
    required this.initialAllDay,
    required this.occurrenceDate,
    required this.calendars,
    required this.initialCollectionId,
  });

  final LocalCalendarItem? event;
  final DateTime? initialStart;
  final bool initialAllDay;
  final DateTime? occurrenceDate;
  final List<WorkspaceCollection> calendars;
  final String? initialCollectionId;

  @override
  State<_EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<_EventEditor> {
  final formKey = GlobalKey<FormState>();
  late final TextEditingController title;
  late final TextEditingController location;
  late final TextEditingController description;
  late final TextEditingController startDate;
  late final TextEditingController startTime;
  late final TextEditingController endDate;
  late final TextEditingController endTime;
  late final TextEditingController interval;
  late final TextEditingController untilDate;
  late final TextEditingController count;
  late bool allDay;
  int? reminderMinutes;
  String? rangeError;
  late _RepeatChoice repeat;
  late _EndChoice endChoice;
  late Set<int> weekdays;
  String? collectionId;

  @override
  void initState() {
    super.initState();
    final event = widget.event;
    final DateTime start;
    final DateTime end;
    if (event != null) {
      allDay = event.allDay;
      start = event.startsAt;
      end = allDay
          ? event.endsAt.subtract(const Duration(days: 1))
          : event.endsAt;
      reminderMinutes = event.reminderMinutesBefore;
      collectionId = event.collectionId;
    } else {
      allDay = widget.initialAllDay;
      final seed = widget.initialStart ?? DateTime.now();
      start = allDay ? dateOnly(seed) : _nextHalfHour(seed);
      end = allDay ? start : start.add(const Duration(minutes: 30));
      reminderMinutes = 15;
      collectionId = widget.initialCollectionId;
    }
    if (collectionId != null &&
        !widget.calendars.any((calendar) => calendar.id == collectionId)) {
      collectionId = null;
    }
    final rule = event?.recurrence;
    repeat = _RepeatChoice.of(rule?.frequency);
    endChoice = rule?.until != null
        ? _EndChoice.onDate
        : rule?.count != null
        ? _EndChoice.afterCount
        : _EndChoice.never;
    weekdays = {...?rule?.weekdays};
    if (weekdays.isEmpty) weekdays = {start.weekday};
    title = TextEditingController(text: event?.title ?? '');
    location = TextEditingController(text: event?.location ?? '');
    description = TextEditingController(text: event?.description ?? '');
    startDate = TextEditingController(text: formatDate(start));
    startTime = TextEditingController(text: formatClock(start));
    endDate = TextEditingController(text: formatDate(end));
    endTime = TextEditingController(text: formatClock(end));
    interval = TextEditingController(text: '${rule?.interval ?? 1}');
    untilDate = TextEditingController(
      text: rule?.until == null ? '' : formatDate(rule!.until!),
    );
    count = TextEditingController(text: '${rule?.count ?? 10}');
  }

  @override
  void dispose() {
    for (final controller in [
      title,
      location,
      description,
      startDate,
      startTime,
      endDate,
      endTime,
      interval,
      untilDate,
      count,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Resolves the typed range; null when a field is still invalid.
  (DateTime, DateTime)? resolvedRange() {
    final startDay = parseGermanDate(startDate.text);
    final endDay = parseGermanDate(endDate.text);
    if (startDay == null || endDay == null) return null;
    if (allDay) {
      return (startDay, endDay.add(const Duration(days: 1)));
    }
    final startClock = parseClock(startTime.text);
    final endClock = parseClock(endTime.text);
    if (startClock == null || endClock == null) return null;
    return (combine(startDay, startClock), combine(endDay, endClock));
  }

  Recurrence? resolvedRecurrence() {
    final frequency = repeat.frequency;
    if (frequency == null) return null;
    final every = int.tryParse(interval.text.trim()) ?? 1;
    return Recurrence(
      frequency: frequency,
      interval: every.clamp(1, 999),
      weekdays: frequency == RecurrenceFrequency.weekly
          ? (weekdays.toList()..sort())
          : const [],
      until: endChoice == _EndChoice.onDate
          ? parseGermanDate(
              untilDate.text,
            )?.add(const Duration(hours: 23, minutes: 59))
          : null,
      count: endChoice == _EndChoice.afterCount
          ? int.tryParse(count.text.trim())?.clamp(1, 9999)
          : null,
    );
  }

  void save() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final range = resolvedRange();
    if (range == null) return;
    final (start, end) = range;
    if (!end.isAfter(start)) {
      setState(() => rangeError = context.l10n.eventEndBeforeStart);
      return;
    }
    final recurrence = resolvedRecurrence();
    if (recurrence != null &&
        recurrence.frequency == RecurrenceFrequency.weekly &&
        recurrence.weekdays.isEmpty) {
      setState(() => rangeError = context.l10n.eventWeekdayRequired);
      return;
    }
    if (endChoice == _EndChoice.onDate &&
        recurrence != null &&
        recurrence.until == null) {
      setState(() => rangeError = context.l10n.eventSeriesEndRequired);
      return;
    }
    final original = widget.event;
    final timingChanged =
        original == null ||
        original.startsAt != start ||
        original.reminderMinutesBefore != reminderMinutes;
    final event = LocalCalendarItem(
      id:
          original?.id ??
          'local.event.${DateTime.now().microsecondsSinceEpoch}',
      title: title.text.trim(),
      startsAt: start,
      endsAt: end,
      allDay: allDay,
      location: location.text.trim().isEmpty ? null : location.text.trim(),
      description: description.text.trim().isEmpty
          ? null
          : description.text.trim(),
      reminderMinutesBefore: reminderMinutes,
      reminderDismissedThrough: timingChanged
          ? null
          : original.reminderDismissedThrough,
      recurrence: recurrence,
      exceptionDates: recurrence == null
          ? const []
          : (original?.exceptionDates ?? const []),
      collectionId: collectionId,
    );
    Navigator.pop(context, EventEditorResult(EditorAction.save, event));
  }

  Future<bool> confirm(String title, String message, Key key) async {
    final confirmed = await showMaicentaDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.l10n.eventCancel),
          ),
          FilledButton(
            key: key,
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.l10n.eventDelete),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> deleteSeries() async {
    final event = widget.event;
    if (event == null) return;
    final l10n = context.l10n;
    final confirmed = await confirm(
      event.recurring ? l10n.eventDeleteSeriesTitle : l10n.eventDeleteTitle,
      event.recurring
          ? l10n.eventDeleteSeriesMessage(event.title)
          : l10n.eventDeleteMessage(event.title),
      const Key('event-delete-confirm'),
    );
    if (!confirmed || !mounted) return;
    Navigator.pop(context, EventEditorResult(EditorAction.delete, event));
  }

  Future<void> deleteOccurrence() async {
    final event = widget.event;
    final date = widget.occurrenceDate;
    if (event == null || date == null) return;
    final l10n = context.l10n;
    final confirmed = await confirm(
      l10n.eventDeleteOccurrenceTitle,
      l10n.eventDeleteOccurrenceMessage(formatDate(date)),
      const Key('event-delete-occurrence-confirm'),
    );
    if (!confirmed || !mounted) return;
    final updated = event.copyWith(
      exceptionDates: {...event.exceptionDates, formatIsoDate(date)}.toList()
        ..sort(),
    );
    Navigator.pop(context, EventEditorResult(EditorAction.save, updated));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.event != null;
    final recurringOccurrence =
        editing && widget.event!.recurring && widget.occurrenceDate != null;
    return EditorDialog(
      title: editing ? l10n.eventEditTitle : l10n.eventNewTitle,
      icon: Icons.event_outlined,
      leading: [
        if (recurringOccurrence)
          TextButton.icon(
            key: const Key('event-delete-occurrence'),
            onPressed: deleteOccurrence,
            icon: const Icon(Icons.event_busy_outlined, size: 18),
            label: Text(l10n.eventDeleteOccurrence),
          ),
        if (editing)
          TextButton.icon(
            key: const Key('event-delete'),
            onPressed: deleteSeries,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(
              recurringOccurrence ? l10n.eventDeleteSeries : l10n.eventDelete,
            ),
          ),
      ],
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.eventCancel),
        ),
        FilledButton(
          key: const Key('event-save'),
          onPressed: save,
          child: Text(l10n.eventSave),
        ),
      ],
      children: [
        Form(
          key: formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('event-title'),
                controller: title,
                autofocus: !editing,
                decoration: InputDecoration(labelText: l10n.eventSubject),
                textInputAction: TextInputAction.next,
                validator: (value) => (value?.trim().isEmpty ?? true)
                    ? l10n.eventSubjectRequired
                    : null,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: TextFormField(
                      key: const Key('event-location'),
                      controller: location,
                      decoration: InputDecoration(
                        labelText: l10n.eventLocation,
                        prefixIcon: const Icon(Icons.place_outlined, size: 18),
                      ),
                    ),
                  ),
                  if (widget.calendars.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String?>(
                        key: const Key('event-calendar'),
                        isExpanded: true,
                        initialValue: collectionId,
                        decoration: InputDecoration(
                          labelText: l10n.eventCalendar,
                        ),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(l10n.eventPersonalCalendar),
                          ),
                          for (final calendar in widget.calendars)
                            DropdownMenuItem<String?>(
                              value: calendar.id,
                              child: Text(
                                calendar.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => collectionId = value),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                key: const Key('event-all-day'),
                value: allDay,
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.eventAllDay),
                onChanged: (value) => setState(() {
                  allDay = value ?? false;
                  rangeError = null;
                }),
              ),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: DateField(
                      fieldKey: const Key('event-start-date'),
                      controller: startDate,
                      label: l10n.eventStart,
                      required: true,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TimeField(
                      fieldKey: const Key('event-start-time'),
                      controller: startTime,
                      label: l10n.eventTime,
                      enabled: !allDay,
                      required: !allDay,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: DateField(
                      fieldKey: const Key('event-end-date'),
                      controller: endDate,
                      label: l10n.eventEnd,
                      required: true,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: TimeField(
                      fieldKey: const Key('event-end-time'),
                      controller: endTime,
                      label: l10n.eventTime,
                      enabled: !allDay,
                      required: !allDay,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                  ),
                ],
              ),
              if (rangeError case final error?)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    error,
                    key: const Key('event-range-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _recurrenceSection(context),
              const SizedBox(height: 12),
              DropdownButtonFormField<int?>(
                key: const Key('event-reminder'),
                isExpanded: true,
                initialValue: reminderMinutes,
                decoration: InputDecoration(
                  labelText: l10n.eventReminder,
                  prefixIcon: const Icon(
                    Icons.notifications_outlined,
                    size: 18,
                  ),
                ),
                items: [
                  DropdownMenuItem<int?>(
                    value: null,
                    child: Text(reminderLeadLabel(null)),
                  ),
                  for (final minutes in eventReminderChoices)
                    DropdownMenuItem<int?>(
                      value: minutes,
                      child: Text(reminderLeadLabel(minutes)),
                    ),
                ],
                onChanged: (value) => setState(() => reminderMinutes = value),
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('event-description'),
                controller: description,
                decoration: InputDecoration(
                  labelText: l10n.eventDescription,
                  alignLabelWithHint: true,
                ),
                minLines: 4,
                maxLines: 10,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _recurrenceSection(BuildContext context) {
    final palette = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final every = int.tryParse(interval.text.trim()) ?? 2;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 3,
                child: DropdownButtonFormField<_RepeatChoice>(
                  key: const Key('event-repeat'),
                  isExpanded: true,
                  initialValue: repeat,
                  decoration: InputDecoration(
                    labelText: l10n.eventRepeat,
                    prefixIcon: const Icon(Icons.repeat, size: 18),
                  ),
                  items: [
                    for (final choice in _RepeatChoice.values)
                      DropdownMenuItem(
                        value: choice,
                        child: Text(choice.label(l10n)),
                      ),
                  ],
                  onChanged: (value) => setState(() {
                    repeat = value ?? _RepeatChoice.none;
                    rangeError = null;
                  }),
                ),
              ),
              if (repeat != _RepeatChoice.none) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    key: const Key('event-repeat-interval'),
                    controller: interval,
                    decoration: InputDecoration(
                      labelText: l10n.eventRepeatEvery,
                      suffixText: switch (repeat) {
                        _RepeatChoice.daily => l10n.eventRepeatUnitDays(every),
                        _RepeatChoice.weekly => l10n.eventRepeatUnitWeeks(
                          every,
                        ),
                        _RepeatChoice.monthly => l10n.eventRepeatUnitMonths(
                          every,
                        ),
                        _RepeatChoice.yearly => l10n.eventRepeatUnitYears(
                          every,
                        ),
                        _RepeatChoice.none => '',
                      },
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    validator: (value) {
                      final parsed = int.tryParse(value?.trim() ?? '');
                      return parsed == null || parsed < 1
                          ? l10n.eventNumberRequired
                          : null;
                    },
                  ),
                ),
              ],
            ],
          ),
          if (repeat == _RepeatChoice.weekly) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                for (var day = 1; day <= 7; day++)
                  FilterChip(
                    key: Key('event-weekday-$day'),
                    label: Text(weekdayShortNames[day - 1]),
                    selected: weekdays.contains(day),
                    onSelected: (selected) => setState(() {
                      if (selected) {
                        weekdays.add(day);
                      } else {
                        weekdays.remove(day);
                      }
                      rangeError = null;
                    }),
                  ),
              ],
            ),
          ],
          if (repeat != _RepeatChoice.none) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<_EndChoice>(
                    key: const Key('event-repeat-end'),
                    isExpanded: true,
                    initialValue: endChoice,
                    decoration: InputDecoration(labelText: l10n.eventRepeatEnd),
                    items: [
                      for (final choice in _EndChoice.values)
                        DropdownMenuItem(
                          value: choice,
                          child: Text(choice.label(l10n)),
                        ),
                    ],
                    onChanged: (value) => setState(() {
                      endChoice = value ?? _EndChoice.never;
                      rangeError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: switch (endChoice) {
                    _EndChoice.onDate => DateField(
                      fieldKey: const Key('event-repeat-until'),
                      controller: untilDate,
                      label: l10n.eventRepeatUntil,
                      required: true,
                      onChanged: () => setState(() => rangeError = null),
                    ),
                    _EndChoice.afterCount => TextFormField(
                      key: const Key('event-repeat-count'),
                      controller: count,
                      decoration: InputDecoration(
                        labelText: l10n.eventRepeatCount,
                      ),
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      validator: (value) {
                        final parsed = int.tryParse(value?.trim() ?? '');
                        return parsed == null || parsed < 1
                            ? l10n.eventNumberRequired
                            : null;
                      },
                    ),
                    _EndChoice.never => const SizedBox.shrink(),
                  },
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              describeRecurrence(resolvedRecurrence()),
              key: const Key('event-repeat-summary'),
              style: TextStyle(fontSize: 12, color: palette.primary),
            ),
          ],
        ],
      ),
    );
  }
}
