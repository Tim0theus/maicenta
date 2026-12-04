// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get mailModule => 'E-Mail';

  @override
  String get favorites => 'Favoriten';

  @override
  String get localArea => 'Lokaler Bereich';

  @override
  String get noMailAccountConnected => 'Kein Mailkonto verbunden';

  @override
  String mailAccountsConnected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Mailkonten verbunden',
      one: '1 Mailkonto verbunden',
    );
    return '$_temp0';
  }

  @override
  String get unreadEmails => 'Ungelesene E-Mails';

  @override
  String get followUp => 'Zur Nachverfolgung';

  @override
  String get accountMenu => 'Kontomenü';

  @override
  String get accountSettings => 'Kontoeinstellungen';

  @override
  String get newLocalFolder => 'Neuer lokaler Ordner';

  @override
  String get mailboxInbox => 'Posteingang';

  @override
  String get mailboxDrafts => 'Entwürfe';

  @override
  String get mailboxSent => 'Gesendet';

  @override
  String get mailboxArchive => 'Archiv';

  @override
  String get mailboxTrash => 'Papierkorb';

  @override
  String get mailboxJunk => 'Spam';

  @override
  String get virtualFlagged => 'Markiert';

  @override
  String get virtualUnread => 'Ungelesen';

  @override
  String get optionsLanguage => 'Sprache';

  @override
  String get optionsLanguageSystem => 'Systemsprache';

  @override
  String get datesMonday => 'Montag';

  @override
  String get datesTuesday => 'Dienstag';

  @override
  String get datesWednesday => 'Mittwoch';

  @override
  String get datesThursday => 'Donnerstag';

  @override
  String get datesFriday => 'Freitag';

  @override
  String get datesSaturday => 'Samstag';

  @override
  String get datesSunday => 'Sonntag';

  @override
  String get datesMondayShort => 'Mo';

  @override
  String get datesTuesdayShort => 'Di';

  @override
  String get datesWednesdayShort => 'Mi';

  @override
  String get datesThursdayShort => 'Do';

  @override
  String get datesFridayShort => 'Fr';

  @override
  String get datesSaturdayShort => 'Sa';

  @override
  String get datesSundayShort => 'So';

  @override
  String get datesJanuary => 'Januar';

  @override
  String get datesFebruary => 'Februar';

  @override
  String get datesMarch => 'März';

  @override
  String get datesApril => 'April';

  @override
  String get datesMay => 'Mai';

  @override
  String get datesJune => 'Juni';

  @override
  String get datesJuly => 'Juli';

  @override
  String get datesAugust => 'August';

  @override
  String get datesSeptember => 'September';

  @override
  String get datesOctober => 'Oktober';

  @override
  String get datesNovember => 'November';

  @override
  String get datesDecember => 'Dezember';

  @override
  String datesShortDate(String day, String month, String year) {
    return '$day.$month.$year';
  }

  @override
  String datesDateTime(String date, String time) {
    return '$date $time';
  }

  @override
  String datesLongDate(String weekday, String day, String month, String year) {
    return '$weekday, $day. $month $year';
  }

  @override
  String datesMediumDate(String day, String month, String year) {
    return '$day. $month $year';
  }

  @override
  String datesMonthYear(String month, String year) {
    return '$month $year';
  }

  @override
  String get datesToday => 'Heute';

  @override
  String get datesTomorrow => 'Morgen';

  @override
  String get datesYesterday => 'Gestern';

  @override
  String get datesDateHint => 'TT.MM.JJJJ';

  @override
  String get datesPickDate => 'Datum wählen';

  @override
  String get datesDateRequired => 'Bitte ein Datum eingeben.';

  @override
  String get datesDateFormatError => 'Format: TT.MM.JJJJ';

  @override
  String get datesTimeHint => 'HH:MM';

  @override
  String get datesPickTime => 'Uhrzeit wählen';

  @override
  String get datesTimeRequired => 'Bitte eine Uhrzeit eingeben.';

  @override
  String get datesTimeFormatError => 'Format: HH:MM';

  @override
  String get calendarViewDay => 'Tag';

  @override
  String get calendarViewWorkWeek => 'Arbeitswoche';

  @override
  String get calendarViewWeek => 'Woche';

  @override
  String get calendarViewMonth => 'Monat';

  @override
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  ) {
    return '$startDay. – $endDay. $month $year';
  }

  @override
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  ) {
    return '$startDay. $startMonth – $endDay. $endMonth $year';
  }

  @override
  String calendarRange(String start, String end) {
    return '$start – $end';
  }

  @override
  String get calendarPreviousMonth => 'Vorheriger Monat';

  @override
  String get calendarNextMonth => 'Nächster Monat';

  @override
  String get calendarPrevious => 'Zurück';

  @override
  String get calendarNext => 'Weiter';

  @override
  String calendarDayHeader(String weekday, String day) {
    return '$weekday, $day.';
  }

  @override
  String get calendarAllDayRow => 'ganztägig';

  @override
  String calendarMoreEvents(int count) {
    return '+$count weitere';
  }

  @override
  String get eventEditTitle => 'Termin bearbeiten';

  @override
  String get eventNewTitle => 'Neuer Termin';

  @override
  String get eventDeleteOccurrence => 'Nur diesen Termin';

  @override
  String get eventDeleteSeries => 'Ganze Serie';

  @override
  String get eventDelete => 'Löschen';

  @override
  String get eventCancel => 'Abbrechen';

  @override
  String get eventSave => 'Speichern';

  @override
  String get eventDeleteSeriesTitle => 'Gesamte Serie löschen?';

  @override
  String get eventDeleteTitle => 'Termin löschen?';

  @override
  String eventDeleteSeriesMessage(String title) {
    return '„$title“ wird mit allen Wiederholungen entfernt.';
  }

  @override
  String eventDeleteMessage(String title) {
    return '„$title“ wird endgültig entfernt.';
  }

  @override
  String get eventDeleteOccurrenceTitle => 'Nur diesen Termin löschen?';

  @override
  String eventDeleteOccurrenceMessage(String date) {
    return 'Der Termin am $date wird aus der Serie entfernt; alle anderen Wiederholungen bleiben.';
  }

  @override
  String get eventEndBeforeStart => 'Das Ende muss nach dem Beginn liegen.';

  @override
  String get eventWeekdayRequired => 'Bitte mindestens einen Wochentag wählen.';

  @override
  String get eventSeriesEndRequired => 'Bitte ein Enddatum der Serie eingeben.';

  @override
  String get eventSubject => 'Betreff';

  @override
  String get eventSubjectRequired => 'Bitte einen Betreff eingeben.';

  @override
  String get eventLocation => 'Ort';

  @override
  String get eventCalendar => 'Kalender';

  @override
  String get eventPersonalCalendar => 'Persönlicher Kalender';

  @override
  String get eventAllDay => 'Ganztägiges Ereignis';

  @override
  String get eventStart => 'Beginn';

  @override
  String get eventTime => 'Uhrzeit';

  @override
  String get eventEnd => 'Ende';

  @override
  String get eventReminder => 'Erinnerung';

  @override
  String get eventDescription => 'Beschreibung';

  @override
  String get eventRepeat => 'Wiederholung';

  @override
  String get eventRepeatEvery => 'Alle';

  @override
  String eventRepeatUnitDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tage',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wochen',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Monate',
    );
    return '$_temp0';
  }

  @override
  String eventRepeatUnitYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Jahre',
    );
    return '$_temp0';
  }

  @override
  String get eventNumberRequired => 'Zahl ab 1';

  @override
  String get eventRepeatEnd => 'Ende';

  @override
  String get eventRepeatEndNever => 'Nie';

  @override
  String get eventRepeatEndOnDate => 'Am Datum';

  @override
  String get eventRepeatEndAfterCount => 'Nach Anzahl';

  @override
  String get eventRepeatUntil => 'Bis';

  @override
  String get eventRepeatCount => 'Termine';

  @override
  String get recurrenceNone => 'Keine Wiederholung';

  @override
  String get recurrenceDaily => 'Täglich';

  @override
  String get recurrenceWeekly => 'Wöchentlich';

  @override
  String get recurrenceMonthly => 'Monatlich';

  @override
  String get recurrenceYearly => 'Jährlich';

  @override
  String recurrenceEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Tage',
      one: 'Täglich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Wochen',
      one: 'Wöchentlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Monate',
      one: 'Monatlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceEveryYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Jahre',
      one: 'Jährlich',
    );
    return '$_temp0';
  }

  @override
  String recurrenceOnWeekdays(String rule, String weekdays) {
    return '$rule am $weekdays';
  }

  @override
  String recurrenceUntil(String rule, String date) {
    return '$rule bis $date';
  }

  @override
  String recurrenceCount(String rule, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$rule, $count Termine',
    );
    return '$_temp0';
  }

  @override
  String reminderCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Erinnerungen',
      one: '1 Erinnerung',
    );
    return '$_temp0';
  }

  @override
  String get reminderSnoozeTooltip => 'Erneut erinnern';

  @override
  String reminderSnoozeMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Minuten erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Stunden erneut erinnern',
      one: 'In 1 Stunde erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String reminderSnoozeDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'In $count Tagen erneut erinnern',
      one: 'In 1 Tag erneut erinnern',
    );
    return '$_temp0';
  }

  @override
  String get reminderDueNow => 'Fällig jetzt';

  @override
  String reminderDueMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Minuten',
    );
    return '$_temp0';
  }

  @override
  String reminderDueHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Stunden',
    );
    return '$_temp0';
  }

  @override
  String reminderDueDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Fällig seit $count Tagen',
      one: 'Fällig seit 1 Tag',
    );
    return '$_temp0';
  }

  @override
  String get reminderLater => 'Später';

  @override
  String get reminderDismiss => 'Schließen';

  @override
  String get reminderHideAll => 'Ausblenden';

  @override
  String get reminderDismissAll => 'Alle schließen';

  @override
  String get notificationOpen => 'Öffnen';

  @override
  String get itemsPriorityLow => 'Niedrig';

  @override
  String get itemsPriorityNormal => 'Normal';

  @override
  String get itemsPriorityHigh => 'Hoch';

  @override
  String get itemsStatusNotStarted => 'Nicht begonnen';

  @override
  String get itemsStatusInProgress => 'In Bearbeitung';

  @override
  String get itemsStatusWaiting => 'Wartet auf jemand anderen';

  @override
  String get itemsStatusDeferred => 'Zurückgestellt';

  @override
  String get itemsStatusCompleted => 'Erledigt';

  @override
  String get itemsContactWork => 'Geschäftlich';

  @override
  String get itemsContactHome => 'Privat';

  @override
  String get itemsContactMobile => 'Mobil';

  @override
  String get itemsContactFax => 'Fax';

  @override
  String get itemsContactOther => 'Sonstige';

  @override
  String get itemsCollectionCalendar => 'Kalender';

  @override
  String get itemsCollectionTaskList => 'Aufgabenliste';

  @override
  String get itemsCollectionAddressBook => 'Adressbuch';

  @override
  String get itemsReminderNone => 'Keine';

  @override
  String get itemsReminderAtStart => 'Zum Beginn';

  @override
  String itemsReminderMinutesBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Minuten vorher',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderHoursBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Stunden vorher',
      one: '1 Stunde vorher',
    );
    return '$_temp0';
  }

  @override
  String itemsReminderDaysBefore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Tage vorher',
      one: '1 Tag vorher',
    );
    return '$_temp0';
  }

  @override
  String get itemsAllDay => 'Ganztägig';

  @override
  String get itemsDueNoDate => 'Ohne Datum';
}
