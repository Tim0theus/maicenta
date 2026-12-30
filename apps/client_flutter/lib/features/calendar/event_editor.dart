import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../workspace/linked_text_field.dart';
import '../workspace/german_dates.dart';
import '../workspace/workspace_items.dart';
import 'meeting_links.dart';
import 'recurrence.dart';
import '../workspace/floating_windows.dart';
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
  Widget editor(BuildContext _) => _EventEditor(
    event: event,
    initialStart: initialStart,
    initialAllDay: initialAllDay,
    occurrenceDate: occurrenceDate,
    calendars: calendars,
    initialCollectionId: initialCollectionId,
  );
  // Wide enough for the side-by-side layout where the screen allows it.
  final screen = MediaQuery.sizeOf(context);
  return showFloatingWindow<EventEditorResult>(
    context,
    id: event == null
        ? null
        : 'event:${event.id}:${occurrenceDate?.toIso8601String() ?? ''}',
    title: event?.title ?? context.l10n.eventNewTitle,
    icon: Icons.event_outlined,
    size: Size(
      (screen.width - 160).clamp(680.0, eventEditorMaxWidth + 128),
      760,
    ),
    builder: editor,
    fallback: () => showMaicentaDialog<EventEditorResult>(
      context: context,
      barrierDismissible: false,
      builder: editor,
    ),
  );
}

DateTime _nextHalfHour(DateTime value) {
  final minute = value.minute < 30 ? 30 : 60;
  return DateTime(value.year, value.month, value.day, value.hour, minute);
}

/// The event window grows with the app window up to this width.
const eventEditorMaxWidth = 1100.0;

/// From this width on, the event window puts fields side by side.
const eventEditorWideLayout = 860.0;

/// Opens the join link of an online meeting; replaced in tests.
@visibleForTesting
Future<bool> Function(String url) openMeetingLink = openWebLink;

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
      end = allDay ? addDays(event.endsAt, -1) : event.endsAt;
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
      return (startDay, addDays(endDay, 1));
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
    closeFloatingWindow(context, EventEditorResult(EditorAction.save, event));
  }

  Future<bool> confirm(String title, String message, Key key) async {
    final confirmed = await showMaicentaDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => closeDialog(dialogContext, false),
            child: Text(dialogContext.l10n.eventCancel),
          ),
          FilledButton(
            key: key,
            onPressed: () => closeDialog(dialogContext, true),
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
    closeFloatingWindow(context, EventEditorResult(EditorAction.delete, event));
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
    closeFloatingWindow(context, EventEditorResult(EditorAction.save, updated));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final editing = widget.event != null;
    final recurringOccurrence =
        editing && widget.event!.recurring && widget.occurrenceDate != null;
    // Use the width of the window like Outlook does, within reason: the
    // dialog's insets and padding take about 128 pixels.
    final available = MediaQuery.sizeOf(context).width - 128;
    final width = available.clamp(620.0, eventEditorMaxWidth);
    final wide = width >= eventEditorWideLayout;

    final subject = TextFormField(
      key: const Key('event-title'),
      controller: title,
      autofocus: !editing,
      decoration: InputDecoration(labelText: l10n.eventSubject),
      textInputAction: TextInputAction.next,
      validator: (value) =>
          (value?.trim().isEmpty ?? true) ? l10n.eventSubjectRequired : null,
    );
    final place = TextFormField(
      key: const Key('event-location'),
      controller: location,
      decoration: InputDecoration(
        labelText: l10n.eventLocation,
        prefixIcon: const Icon(Icons.place_outlined, size: 18),
      ),
    );
    final calendar = widget.calendars.isEmpty
        ? null
        : DropdownButtonFormField<String?>(
            key: const Key('event-calendar'),
            isExpanded: true,
            initialValue: collectionId,
            decoration: InputDecoration(labelText: l10n.eventCalendar),
            items: [
              DropdownMenuItem<String?>(
                value: null,
                child: Text(l10n.eventPersonalCalendar),
              ),
              for (final calendar in widget.calendars)
                DropdownMenuItem<String?>(
                  value: calendar.id,
                  child: Text(calendar.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => setState(() => collectionId = value),
          );
    final allDayBox = CheckboxListTile(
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
    );
    Widget dateAndTime({
      required Key dateKey,
      required Key timeKey,
      required TextEditingController date,
      required TextEditingController time,
      required String label,
    }) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: DateField(
            fieldKey: dateKey,
            controller: date,
            label: label,
            required: true,
            onChanged: () => setState(() => rangeError = null),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: TimeField(
            fieldKey: timeKey,
            controller: time,
            label: l10n.eventTime,
            enabled: !allDay,
            required: !allDay,
            onChanged: () => setState(() => rangeError = null),
          ),
        ),
      ],
    );
    final start = dateAndTime(
      dateKey: const Key('event-start-date'),
      timeKey: const Key('event-start-time'),
      date: startDate,
      time: startTime,
      label: l10n.eventStart,
    );
    final end = dateAndTime(
      dateKey: const Key('event-end-date'),
      timeKey: const Key('event-end-time'),
      date: endDate,
      time: endTime,
      label: l10n.eventEnd,
    );
    final reminder = DropdownButtonFormField<int?>(
      key: const Key('event-reminder'),
      isExpanded: true,
      initialValue: reminderMinutes,
      decoration: InputDecoration(
        labelText: l10n.eventReminder,
        prefixIcon: const Icon(Icons.notifications_outlined, size: 18),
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
    );
    final notes = LinkedTextField(
      fieldKey: const ValueKey('event-description'),
      controller: description,
      labelText: l10n.eventDescription,
      minLines: wide ? 8 : 4,
      maxLines: wide ? 18 : 10,
    );

    // Side by side in the wide window, stacked otherwise.
    Widget pair(Widget first, Widget second, {int flex = 3, int of = 5}) {
      if (!wide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [first, const SizedBox(height: 12), second],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: flex, child: first),
          const SizedBox(width: 16),
          Expanded(flex: of - flex, child: second),
        ],
      );
    }

    return EditorDialog(
      title: editing ? l10n.eventEditTitle : l10n.eventNewTitle,
      icon: Icons.event_outlined,
      width: width,
      headerActions: [
        ListenableBuilder(
          listenable: Listenable.merge([location, description]),
          builder: (context, _) {
            final meeting = findMeetingLink(
              location: location.text,
              description: description.text,
            );
            return AnimatedSwitcher(
              layoutBuilder: Motion.switcherLayout,
              duration: const Duration(milliseconds: 180),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: meeting == null
                  ? const SizedBox.shrink()
                  : _JoinMeetingButton(
                      key: const Key('event-join-meeting'),
                      meeting: meeting,
                    ),
            );
          },
        ),
      ],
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
          onPressed: () => closeFloatingWindow<void>(context),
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
              subject,
              const SizedBox(height: 12),
              if (calendar == null)
                place
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: place),
                    SizedBox(width: wide ? 16 : 8),
                    Expanded(flex: 2, child: calendar),
                  ],
                ),
              const SizedBox(height: 12),
              allDayBox,
              const SizedBox(height: 4),
              pair(start, end, flex: 1, of: 2),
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
              pair(_recurrenceSection(context), reminder),
              const SizedBox(height: 12),
              notes,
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

/// Joins the online meeting of an event, like Outlook's "Teilnehmen".
class _JoinMeetingButton extends StatelessWidget {
  const _JoinMeetingButton({super.key, required this.meeting});

  final MeetingLink meeting;

  String get serviceName => switch (meeting.service) {
    MeetingService.teams => 'Microsoft Teams',
    MeetingService.zoom => 'Zoom',
    MeetingService.googleMeet => 'Google Meet',
    MeetingService.webex => 'Webex',
    MeetingService.goTo => 'GoTo',
  };

  Future<void> join(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final failed = context.l10n.eventJoinMeetingFailed;
    var opened = false;
    try {
      opened = await openMeetingLink(meeting.url);
    } on Object {
      opened = false;
    }
    if (!opened) {
      messenger?.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: Tooltip(
        message: '${l10n.eventJoinMeetingTooltip(serviceName)}\n${meeting.url}',
        child: FilledButton.icon(
          onPressed: () => join(context),
          icon: const Icon(Icons.videocam_outlined, size: 18),
          label: Text(l10n.eventJoinMeeting),
        ),
      ),
    );
  }
}
