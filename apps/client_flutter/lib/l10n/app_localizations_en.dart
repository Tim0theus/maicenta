// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get mailModule => 'Mail';

  @override
  String get favorites => 'Favorites';

  @override
  String get localArea => 'Local area';

  @override
  String get noMailAccountConnected => 'No mail account connected';

  @override
  String mailAccountsConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mail accounts connected',
      one: '1 mail account connected',
    );
    return '$_temp0';
  }

  @override
  String get unreadEmails => 'Unread Mail';

  @override
  String get followUp => 'For Follow Up';

  @override
  String get accountMenu => 'Account menu';

  @override
  String get accountSettings => 'Account Settings';

  @override
  String get newLocalFolder => 'New local folder';

  @override
  String get mailboxInbox => 'Inbox';

  @override
  String get mailboxDrafts => 'Drafts';

  @override
  String get mailboxSent => 'Sent';

  @override
  String get mailboxArchive => 'Archive';

  @override
  String get mailboxTrash => 'Trash';

  @override
  String get mailboxJunk => 'Junk Email';

  @override
  String get virtualFlagged => 'Flagged';

  @override
  String get virtualUnread => 'Unread';

  @override
  String get optionsLanguage => 'Language';

  @override
  String get optionsLanguageSystem => 'System language';

  @override
  String get datesMonday => 'Monday';

  @override
  String get datesTuesday => 'Tuesday';

  @override
  String get datesWednesday => 'Wednesday';

  @override
  String get datesThursday => 'Thursday';

  @override
  String get datesFriday => 'Friday';

  @override
  String get datesSaturday => 'Saturday';

  @override
  String get datesSunday => 'Sunday';

  @override
  String get datesMondayShort => 'Mon';

  @override
  String get datesTuesdayShort => 'Tue';

  @override
  String get datesWednesdayShort => 'Wed';

  @override
  String get datesThursdayShort => 'Thu';

  @override
  String get datesFridayShort => 'Fri';

  @override
  String get datesSaturdayShort => 'Sat';

  @override
  String get datesSundayShort => 'Sun';

  @override
  String get datesJanuary => 'January';

  @override
  String get datesFebruary => 'February';

  @override
  String get datesMarch => 'March';

  @override
  String get datesApril => 'April';

  @override
  String get datesMay => 'May';

  @override
  String get datesJune => 'June';

  @override
  String get datesJuly => 'July';

  @override
  String get datesAugust => 'August';

  @override
  String get datesSeptember => 'September';

  @override
  String get datesOctober => 'October';

  @override
  String get datesNovember => 'November';

  @override
  String get datesDecember => 'December';

  @override
  String datesShortDate(String day, String month, String year) {
    return '$day/$month/$year';
  }

  @override
  String datesDateTime(String date, String time) {
    return '$date $time';
  }

  @override
  String datesLongDate(String weekday, String day, String month, String year) {
    return '$weekday, $day $month $year';
  }

  @override
  String datesMediumDate(String day, String month, String year) {
    return '$day $month $year';
  }

  @override
  String datesMonthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get datesToday => 'Today';

  @override
  String get datesTomorrow => 'Tomorrow';

  @override
  String get datesYesterday => 'Yesterday';

  @override
  String get datesDateHint => 'DD/MM/YYYY';

  @override
  String get datesPickDate => 'Choose date';

  @override
  String get datesDateRequired => 'Please enter a date.';

  @override
  String get datesDateFormatError => 'Format: DD/MM/YYYY';

  @override
  String get datesTimeHint => 'HH:MM';

  @override
  String get datesPickTime => 'Choose time';

  @override
  String get datesTimeRequired => 'Please enter a time.';

  @override
  String get datesTimeFormatError => 'Format: HH:MM';

  @override
  String get calendarViewDay => 'Day';

  @override
  String get calendarViewWorkWeek => 'Work Week';

  @override
  String get calendarViewWeek => 'Week';

  @override
  String get calendarViewMonth => 'Month';

  @override
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  ) {
    return '$startDay – $endDay $month $year';
  }

  @override
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  ) {
    return '$startDay $startMonth – $endDay $endMonth $year';
  }

  @override
  String calendarRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get calendarPreviousMonth => 'Previous month';

  @override
  String get calendarNextMonth => 'Next month';

  @override
  String get calendarPrevious => 'Back';

  @override
  String get calendarNext => 'Forward';

  @override
  String calendarDayHeader(String weekday, String day) {
    return '$weekday $day';
  }

  @override
  String get calendarAllDayRow => 'all day';

  @override
  String calendarMoreEvents(int count) {
    return '+$count more';
  }

  @override
  String get eventEditTitle => 'Edit Event';

  @override
  String get eventNewTitle => 'New Event';

  @override
  String get eventDeleteOccurrence => 'This occurrence only';

  @override
  String get eventDeleteSeries => 'Entire series';

  @override
  String get eventDelete => 'Delete';

  @override
  String get eventCancel => 'Cancel';

  @override
  String get eventSave => 'Save';

  @override
  String get eventDeleteSeriesTitle => 'Delete entire series?';

  @override
  String get eventDeleteTitle => 'Delete event?';

  @override
  String eventDeleteSeriesMessage(String title) {
    return '“$title” and all of its occurrences will be removed.';
  }

  @override
  String eventDeleteMessage(String title) {
    return '“$title” will be permanently deleted.';
  }

  @override
  String get eventDeleteOccurrenceTitle => 'Delete this occurrence only?';

  @override
  String eventDeleteOccurrenceMessage(String date) {
    return 'The occurrence on $date will be removed from the series; all other occurrences remain.';
  }

  @override
  String get eventEndBeforeStart => 'The end must be after the start.';

  @override
  String get eventWeekdayRequired => 'Please choose at least one weekday.';

  @override
  String get eventSeriesEndRequired =>
      'Please enter an end date for the series.';

  @override
  String get eventSubject => 'Title';

  @override
  String get eventSubjectRequired => 'Please enter a title.';

  @override
  String get eventLocation => 'Location';

  @override
  String get eventCalendar => 'Calendar';

  @override
  String get eventPersonalCalendar => 'Personal calendar';

  @override
  String get eventAllDay => 'All-day event';

  @override
  String get eventStart => 'Start';

  @override
  String get eventTime => 'Time';

  @override
  String get eventEnd => 'End';

  @override
  String get eventReminder => 'Reminder';

  @override
  String get eventDescription => 'Description';

  @override
  String get eventRepeat => 'Repeat';

  @override
  String get eventRepeatEvery => 'Every';

  @override
  String eventRepeatUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'days',
      one: 'day',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'weeks',
      one: 'week',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'months',
      one: 'month',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'years',
      one: 'year',
    );
    return '$_temp0';
  }

  @override
  String get eventNumberRequired => 'Number from 1';

  @override
  String get eventRepeatEnd => 'Ends';

  @override
  String get eventRepeatEndNever => 'Never';

  @override
  String get eventRepeatEndOnDate => 'On date';

  @override
  String get eventRepeatEndAfterCount => 'After occurrences';

  @override
  String get eventRepeatUntil => 'Until';

  @override
  String get eventRepeatCount => 'Occurrences';

  @override
  String get recurrenceNone => 'Does not repeat';

  @override
  String get recurrenceDaily => 'Daily';

  @override
  String get recurrenceWeekly => 'Weekly';

  @override
  String get recurrenceMonthly => 'Monthly';

  @override
  String get recurrenceYearly => 'Yearly';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Daily',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Weekly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count months',
      one: 'Monthly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count years',
      one: 'Yearly',
    );
    return '$_temp0';
  }

  @override
  String recurrenceOnWeekdays(String rule, String weekdays) {
    return '$rule on $weekdays';
  }

  @override
  String recurrenceUntil(String rule, String date) {
    return '$rule until $date';
  }

  @override
  String recurrenceCount(String rule, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$rule, $count times',
      one: '$rule, once',
    );
    return '$_temp0';
  }

  @override
  String reminderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Reminders',
      one: '1 Reminder',
    );
    return '$_temp0';
  }

  @override
  String get reminderSnoozeTooltip => 'Remind again';

  @override
  String reminderSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count minutes',
      one: 'Remind me in 1 minute',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count hours',
      one: 'Remind me in 1 hour',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Remind me in $count days',
      one: 'Remind me in 1 day',
    );
    return '$_temp0';
  }

  @override
  String get reminderDueNow => 'Due now';

  @override
  String reminderDueMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count minutes ago',
      one: 'Due 1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String reminderDueHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count hours ago',
      one: 'Due 1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String reminderDueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Due $count days ago',
      one: 'Due 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get reminderLater => 'Snooze';

  @override
  String get reminderDismiss => 'Dismiss';

  @override
  String get reminderHideAll => 'Hide';

  @override
  String get reminderDismissAll => 'Dismiss All';

  @override
  String get notificationOpen => 'Open';

  @override
  String get itemsPriorityLow => 'Low';

  @override
  String get itemsPriorityNormal => 'Normal';

  @override
  String get itemsPriorityHigh => 'High';

  @override
  String get itemsStatusNotStarted => 'Not Started';

  @override
  String get itemsStatusInProgress => 'In Progress';

  @override
  String get itemsStatusWaiting => 'Waiting on someone else';

  @override
  String get itemsStatusDeferred => 'Deferred';

  @override
  String get itemsStatusCompleted => 'Completed';

  @override
  String get itemsContactWork => 'Work';

  @override
  String get itemsContactHome => 'Home';

  @override
  String get itemsContactMobile => 'Mobile';

  @override
  String get itemsContactFax => 'Fax';

  @override
  String get itemsContactOther => 'Other';

  @override
  String get itemsCollectionCalendar => 'Calendar';

  @override
  String get itemsCollectionTaskList => 'Task list';

  @override
  String get itemsCollectionAddressBook => 'Address book';

  @override
  String get itemsReminderNone => 'None';

  @override
  String get itemsReminderAtStart => 'At start time';

  @override
  String itemsReminderMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes before',
      one: '1 minute before',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours before',
      one: '1 hour before',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days before',
      one: '1 day before',
    );
    return '$_temp0';
  }

  @override
  String get itemsAllDay => 'All day';

  @override
  String get itemsDueNoDate => 'No date';
}
