import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @mailModule.
  ///
  /// In de, this message translates to:
  /// **'E-Mail'**
  String get mailModule;

  /// No description provided for @favorites.
  ///
  /// In de, this message translates to:
  /// **'Favoriten'**
  String get favorites;

  /// No description provided for @localArea.
  ///
  /// In de, this message translates to:
  /// **'Lokaler Bereich'**
  String get localArea;

  /// No description provided for @noMailAccountConnected.
  ///
  /// In de, this message translates to:
  /// **'Kein Mailkonto verbunden'**
  String get noMailAccountConnected;

  /// No description provided for @mailAccountsConnected.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, one{1 Mailkonto verbunden} other{{count} Mailkonten verbunden}}'**
  String mailAccountsConnected(int count);

  /// No description provided for @unreadEmails.
  ///
  /// In de, this message translates to:
  /// **'Ungelesene E-Mails'**
  String get unreadEmails;

  /// No description provided for @followUp.
  ///
  /// In de, this message translates to:
  /// **'Zur Nachverfolgung'**
  String get followUp;

  /// No description provided for @accountMenu.
  ///
  /// In de, this message translates to:
  /// **'Kontomenü'**
  String get accountMenu;

  /// No description provided for @accountSettings.
  ///
  /// In de, this message translates to:
  /// **'Kontoeinstellungen'**
  String get accountSettings;

  /// No description provided for @newLocalFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer lokaler Ordner'**
  String get newLocalFolder;

  /// No description provided for @mailboxInbox.
  ///
  /// In de, this message translates to:
  /// **'Posteingang'**
  String get mailboxInbox;

  /// No description provided for @mailboxDrafts.
  ///
  /// In de, this message translates to:
  /// **'Entwürfe'**
  String get mailboxDrafts;

  /// No description provided for @mailboxSent.
  ///
  /// In de, this message translates to:
  /// **'Gesendet'**
  String get mailboxSent;

  /// No description provided for @mailboxArchive.
  ///
  /// In de, this message translates to:
  /// **'Archiv'**
  String get mailboxArchive;

  /// No description provided for @mailboxTrash.
  ///
  /// In de, this message translates to:
  /// **'Papierkorb'**
  String get mailboxTrash;

  /// No description provided for @mailboxJunk.
  ///
  /// In de, this message translates to:
  /// **'Spam'**
  String get mailboxJunk;

  /// No description provided for @virtualFlagged.
  ///
  /// In de, this message translates to:
  /// **'Markiert'**
  String get virtualFlagged;

  /// No description provided for @virtualUnread.
  ///
  /// In de, this message translates to:
  /// **'Ungelesen'**
  String get virtualUnread;

  /// No description provided for @optionsLanguage.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get optionsLanguage;

  /// No description provided for @optionsLanguageSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get optionsLanguageSystem;

  /// No description provided for @datesMonday.
  ///
  /// In de, this message translates to:
  /// **'Montag'**
  String get datesMonday;

  /// No description provided for @datesTuesday.
  ///
  /// In de, this message translates to:
  /// **'Dienstag'**
  String get datesTuesday;

  /// No description provided for @datesWednesday.
  ///
  /// In de, this message translates to:
  /// **'Mittwoch'**
  String get datesWednesday;

  /// No description provided for @datesThursday.
  ///
  /// In de, this message translates to:
  /// **'Donnerstag'**
  String get datesThursday;

  /// No description provided for @datesFriday.
  ///
  /// In de, this message translates to:
  /// **'Freitag'**
  String get datesFriday;

  /// No description provided for @datesSaturday.
  ///
  /// In de, this message translates to:
  /// **'Samstag'**
  String get datesSaturday;

  /// No description provided for @datesSunday.
  ///
  /// In de, this message translates to:
  /// **'Sonntag'**
  String get datesSunday;

  /// No description provided for @datesMondayShort.
  ///
  /// In de, this message translates to:
  /// **'Mo'**
  String get datesMondayShort;

  /// No description provided for @datesTuesdayShort.
  ///
  /// In de, this message translates to:
  /// **'Di'**
  String get datesTuesdayShort;

  /// No description provided for @datesWednesdayShort.
  ///
  /// In de, this message translates to:
  /// **'Mi'**
  String get datesWednesdayShort;

  /// No description provided for @datesThursdayShort.
  ///
  /// In de, this message translates to:
  /// **'Do'**
  String get datesThursdayShort;

  /// No description provided for @datesFridayShort.
  ///
  /// In de, this message translates to:
  /// **'Fr'**
  String get datesFridayShort;

  /// No description provided for @datesSaturdayShort.
  ///
  /// In de, this message translates to:
  /// **'Sa'**
  String get datesSaturdayShort;

  /// No description provided for @datesSundayShort.
  ///
  /// In de, this message translates to:
  /// **'So'**
  String get datesSundayShort;

  /// No description provided for @datesJanuary.
  ///
  /// In de, this message translates to:
  /// **'Januar'**
  String get datesJanuary;

  /// No description provided for @datesFebruary.
  ///
  /// In de, this message translates to:
  /// **'Februar'**
  String get datesFebruary;

  /// No description provided for @datesMarch.
  ///
  /// In de, this message translates to:
  /// **'März'**
  String get datesMarch;

  /// No description provided for @datesApril.
  ///
  /// In de, this message translates to:
  /// **'April'**
  String get datesApril;

  /// No description provided for @datesMay.
  ///
  /// In de, this message translates to:
  /// **'Mai'**
  String get datesMay;

  /// No description provided for @datesJune.
  ///
  /// In de, this message translates to:
  /// **'Juni'**
  String get datesJune;

  /// No description provided for @datesJuly.
  ///
  /// In de, this message translates to:
  /// **'Juli'**
  String get datesJuly;

  /// No description provided for @datesAugust.
  ///
  /// In de, this message translates to:
  /// **'August'**
  String get datesAugust;

  /// No description provided for @datesSeptember.
  ///
  /// In de, this message translates to:
  /// **'September'**
  String get datesSeptember;

  /// No description provided for @datesOctober.
  ///
  /// In de, this message translates to:
  /// **'Oktober'**
  String get datesOctober;

  /// No description provided for @datesNovember.
  ///
  /// In de, this message translates to:
  /// **'November'**
  String get datesNovember;

  /// No description provided for @datesDecember.
  ///
  /// In de, this message translates to:
  /// **'Dezember'**
  String get datesDecember;

  /// No description provided for @datesShortDate.
  ///
  /// In de, this message translates to:
  /// **'{day}.{month}.{year}'**
  String datesShortDate(String day, String month, String year);

  /// No description provided for @datesDateTime.
  ///
  /// In de, this message translates to:
  /// **'{date} {time}'**
  String datesDateTime(String date, String time);

  /// No description provided for @datesLongDate.
  ///
  /// In de, this message translates to:
  /// **'{weekday}, {day}. {month} {year}'**
  String datesLongDate(String weekday, String day, String month, String year);

  /// No description provided for @datesMediumDate.
  ///
  /// In de, this message translates to:
  /// **'{day}. {month} {year}'**
  String datesMediumDate(String day, String month, String year);

  /// No description provided for @datesMonthYear.
  ///
  /// In de, this message translates to:
  /// **'{month} {year}'**
  String datesMonthYear(String month, String year);

  /// No description provided for @datesToday.
  ///
  /// In de, this message translates to:
  /// **'Heute'**
  String get datesToday;

  /// No description provided for @datesTomorrow.
  ///
  /// In de, this message translates to:
  /// **'Morgen'**
  String get datesTomorrow;

  /// No description provided for @datesYesterday.
  ///
  /// In de, this message translates to:
  /// **'Gestern'**
  String get datesYesterday;

  /// No description provided for @datesDateHint.
  ///
  /// In de, this message translates to:
  /// **'TT.MM.JJJJ'**
  String get datesDateHint;

  /// No description provided for @datesPickDate.
  ///
  /// In de, this message translates to:
  /// **'Datum wählen'**
  String get datesPickDate;

  /// No description provided for @datesDateRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ein Datum eingeben.'**
  String get datesDateRequired;

  /// No description provided for @datesDateFormatError.
  ///
  /// In de, this message translates to:
  /// **'Format: TT.MM.JJJJ'**
  String get datesDateFormatError;

  /// No description provided for @datesTimeHint.
  ///
  /// In de, this message translates to:
  /// **'HH:MM'**
  String get datesTimeHint;

  /// No description provided for @datesPickTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit wählen'**
  String get datesPickTime;

  /// No description provided for @datesTimeRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte eine Uhrzeit eingeben.'**
  String get datesTimeRequired;

  /// No description provided for @datesTimeFormatError.
  ///
  /// In de, this message translates to:
  /// **'Format: HH:MM'**
  String get datesTimeFormatError;

  /// No description provided for @calendarViewDay.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get calendarViewDay;

  /// No description provided for @calendarViewWorkWeek.
  ///
  /// In de, this message translates to:
  /// **'Arbeitswoche'**
  String get calendarViewWorkWeek;

  /// No description provided for @calendarViewWeek.
  ///
  /// In de, this message translates to:
  /// **'Woche'**
  String get calendarViewWeek;

  /// No description provided for @calendarViewMonth.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get calendarViewMonth;

  /// No description provided for @calendarRangeSameMonth.
  ///
  /// In de, this message translates to:
  /// **'{startDay}. – {endDay}. {month} {year}'**
  String calendarRangeSameMonth(
    String startDay,
    String endDay,
    String month,
    String year,
  );

  /// No description provided for @calendarRangeSameYear.
  ///
  /// In de, this message translates to:
  /// **'{startDay}. {startMonth} – {endDay}. {endMonth} {year}'**
  String calendarRangeSameYear(
    String startDay,
    String startMonth,
    String endDay,
    String endMonth,
    String year,
  );

  /// No description provided for @calendarRange.
  ///
  /// In de, this message translates to:
  /// **'{start} – {end}'**
  String calendarRange(String start, String end);

  /// No description provided for @calendarPreviousMonth.
  ///
  /// In de, this message translates to:
  /// **'Vorheriger Monat'**
  String get calendarPreviousMonth;

  /// No description provided for @calendarNextMonth.
  ///
  /// In de, this message translates to:
  /// **'Nächster Monat'**
  String get calendarNextMonth;

  /// No description provided for @calendarPrevious.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get calendarPrevious;

  /// No description provided for @calendarNext.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get calendarNext;

  /// No description provided for @calendarDayHeader.
  ///
  /// In de, this message translates to:
  /// **'{weekday}, {day}.'**
  String calendarDayHeader(String weekday, String day);

  /// No description provided for @calendarAllDayRow.
  ///
  /// In de, this message translates to:
  /// **'ganztägig'**
  String get calendarAllDayRow;

  /// No description provided for @calendarMoreEvents.
  ///
  /// In de, this message translates to:
  /// **'+{count} weitere'**
  String calendarMoreEvents(int count);

  /// No description provided for @eventEditTitle.
  ///
  /// In de, this message translates to:
  /// **'Termin bearbeiten'**
  String get eventEditTitle;

  /// No description provided for @eventNewTitle.
  ///
  /// In de, this message translates to:
  /// **'Neuer Termin'**
  String get eventNewTitle;

  /// No description provided for @eventDeleteOccurrence.
  ///
  /// In de, this message translates to:
  /// **'Nur diesen Termin'**
  String get eventDeleteOccurrence;

  /// No description provided for @eventDeleteSeries.
  ///
  /// In de, this message translates to:
  /// **'Ganze Serie'**
  String get eventDeleteSeries;

  /// No description provided for @eventDelete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get eventDelete;

  /// No description provided for @eventCancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get eventCancel;

  /// No description provided for @eventSave.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get eventSave;

  /// No description provided for @eventDeleteSeriesTitle.
  ///
  /// In de, this message translates to:
  /// **'Gesamte Serie löschen?'**
  String get eventDeleteSeriesTitle;

  /// No description provided for @eventDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Termin löschen?'**
  String get eventDeleteTitle;

  /// No description provided for @eventDeleteSeriesMessage.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ wird mit allen Wiederholungen entfernt.'**
  String eventDeleteSeriesMessage(String title);

  /// No description provided for @eventDeleteMessage.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ wird endgültig entfernt.'**
  String eventDeleteMessage(String title);

  /// No description provided for @eventDeleteOccurrenceTitle.
  ///
  /// In de, this message translates to:
  /// **'Nur diesen Termin löschen?'**
  String get eventDeleteOccurrenceTitle;

  /// No description provided for @eventDeleteOccurrenceMessage.
  ///
  /// In de, this message translates to:
  /// **'Der Termin am {date} wird aus der Serie entfernt; alle anderen Wiederholungen bleiben.'**
  String eventDeleteOccurrenceMessage(String date);

  /// No description provided for @eventEndBeforeStart.
  ///
  /// In de, this message translates to:
  /// **'Das Ende muss nach dem Beginn liegen.'**
  String get eventEndBeforeStart;

  /// No description provided for @eventWeekdayRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte mindestens einen Wochentag wählen.'**
  String get eventWeekdayRequired;

  /// No description provided for @eventSeriesEndRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte ein Enddatum der Serie eingeben.'**
  String get eventSeriesEndRequired;

  /// No description provided for @eventSubject.
  ///
  /// In de, this message translates to:
  /// **'Betreff'**
  String get eventSubject;

  /// No description provided for @eventSubjectRequired.
  ///
  /// In de, this message translates to:
  /// **'Bitte einen Betreff eingeben.'**
  String get eventSubjectRequired;

  /// No description provided for @eventLocation.
  ///
  /// In de, this message translates to:
  /// **'Ort'**
  String get eventLocation;

  /// No description provided for @eventCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get eventCalendar;

  /// No description provided for @eventPersonalCalendar.
  ///
  /// In de, this message translates to:
  /// **'Persönlicher Kalender'**
  String get eventPersonalCalendar;

  /// No description provided for @eventAllDay.
  ///
  /// In de, this message translates to:
  /// **'Ganztägiges Ereignis'**
  String get eventAllDay;

  /// No description provided for @eventStart.
  ///
  /// In de, this message translates to:
  /// **'Beginn'**
  String get eventStart;

  /// No description provided for @eventTime.
  ///
  /// In de, this message translates to:
  /// **'Uhrzeit'**
  String get eventTime;

  /// No description provided for @eventEnd.
  ///
  /// In de, this message translates to:
  /// **'Ende'**
  String get eventEnd;

  /// No description provided for @eventReminder.
  ///
  /// In de, this message translates to:
  /// **'Erinnerung'**
  String get eventReminder;

  /// No description provided for @eventDescription.
  ///
  /// In de, this message translates to:
  /// **'Beschreibung'**
  String get eventDescription;

  /// No description provided for @eventRepeat.
  ///
  /// In de, this message translates to:
  /// **'Wiederholung'**
  String get eventRepeat;

  /// No description provided for @eventRepeatEvery.
  ///
  /// In de, this message translates to:
  /// **'Alle'**
  String get eventRepeatEvery;

  /// No description provided for @eventRepeatUnitDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Tage}}'**
  String eventRepeatUnitDays(int count);

  /// No description provided for @eventRepeatUnitWeeks.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Wochen}}'**
  String eventRepeatUnitWeeks(int count);

  /// No description provided for @eventRepeatUnitMonths.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Monate}}'**
  String eventRepeatUnitMonths(int count);

  /// No description provided for @eventRepeatUnitYears.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Jahre}}'**
  String eventRepeatUnitYears(int count);

  /// No description provided for @eventNumberRequired.
  ///
  /// In de, this message translates to:
  /// **'Zahl ab 1'**
  String get eventNumberRequired;

  /// No description provided for @eventRepeatEnd.
  ///
  /// In de, this message translates to:
  /// **'Ende'**
  String get eventRepeatEnd;

  /// No description provided for @eventRepeatEndNever.
  ///
  /// In de, this message translates to:
  /// **'Nie'**
  String get eventRepeatEndNever;

  /// No description provided for @eventRepeatEndOnDate.
  ///
  /// In de, this message translates to:
  /// **'Am Datum'**
  String get eventRepeatEndOnDate;

  /// No description provided for @eventRepeatEndAfterCount.
  ///
  /// In de, this message translates to:
  /// **'Nach Anzahl'**
  String get eventRepeatEndAfterCount;

  /// No description provided for @eventRepeatUntil.
  ///
  /// In de, this message translates to:
  /// **'Bis'**
  String get eventRepeatUntil;

  /// No description provided for @eventRepeatCount.
  ///
  /// In de, this message translates to:
  /// **'Termine'**
  String get eventRepeatCount;

  /// No description provided for @recurrenceNone.
  ///
  /// In de, this message translates to:
  /// **'Keine Wiederholung'**
  String get recurrenceNone;

  /// No description provided for @recurrenceDaily.
  ///
  /// In de, this message translates to:
  /// **'Täglich'**
  String get recurrenceDaily;

  /// No description provided for @recurrenceWeekly.
  ///
  /// In de, this message translates to:
  /// **'Wöchentlich'**
  String get recurrenceWeekly;

  /// No description provided for @recurrenceMonthly.
  ///
  /// In de, this message translates to:
  /// **'Monatlich'**
  String get recurrenceMonthly;

  /// No description provided for @recurrenceYearly.
  ///
  /// In de, this message translates to:
  /// **'Jährlich'**
  String get recurrenceYearly;

  /// No description provided for @recurrenceEveryDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Täglich} other{Alle {count} Tage}}'**
  String recurrenceEveryDays(int count);

  /// No description provided for @recurrenceEveryWeeks.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Wöchentlich} other{Alle {count} Wochen}}'**
  String recurrenceEveryWeeks(int count);

  /// No description provided for @recurrenceEveryMonths.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Monatlich} other{Alle {count} Monate}}'**
  String recurrenceEveryMonths(int count);

  /// No description provided for @recurrenceEveryYears.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Jährlich} other{Alle {count} Jahre}}'**
  String recurrenceEveryYears(int count);

  /// No description provided for @recurrenceOnWeekdays.
  ///
  /// In de, this message translates to:
  /// **'{rule} am {weekdays}'**
  String recurrenceOnWeekdays(String rule, String weekdays);

  /// No description provided for @recurrenceUntil.
  ///
  /// In de, this message translates to:
  /// **'{rule} bis {date}'**
  String recurrenceUntil(String rule, String date);

  /// No description provided for @recurrenceCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{rule}, {count} Termine}}'**
  String recurrenceCount(String rule, int count);

  /// No description provided for @reminderCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Erinnerung} other{{count} Erinnerungen}}'**
  String reminderCount(int count);

  /// No description provided for @reminderSnoozeTooltip.
  ///
  /// In de, this message translates to:
  /// **'Erneut erinnern'**
  String get reminderSnoozeTooltip;

  /// No description provided for @reminderSnoozeMinutes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{In {count} Minuten erneut erinnern}}'**
  String reminderSnoozeMinutes(int count);

  /// No description provided for @reminderSnoozeHours.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{In 1 Stunde erneut erinnern} other{In {count} Stunden erneut erinnern}}'**
  String reminderSnoozeHours(int count);

  /// No description provided for @reminderSnoozeDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{In 1 Tag erneut erinnern} other{In {count} Tagen erneut erinnern}}'**
  String reminderSnoozeDays(int count);

  /// No description provided for @reminderDueNow.
  ///
  /// In de, this message translates to:
  /// **'Fällig jetzt'**
  String get reminderDueNow;

  /// No description provided for @reminderDueMinutes.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Fällig seit {count} Minuten}}'**
  String reminderDueMinutes(int count);

  /// No description provided for @reminderDueHours.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{Fällig seit {count} Stunden}}'**
  String reminderDueHours(int count);

  /// No description provided for @reminderDueDays.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Fällig seit 1 Tag} other{Fällig seit {count} Tagen}}'**
  String reminderDueDays(int count);

  /// No description provided for @reminderLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get reminderLater;

  /// No description provided for @reminderDismiss.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get reminderDismiss;

  /// No description provided for @reminderHideAll.
  ///
  /// In de, this message translates to:
  /// **'Ausblenden'**
  String get reminderHideAll;

  /// No description provided for @reminderDismissAll.
  ///
  /// In de, this message translates to:
  /// **'Alle schließen'**
  String get reminderDismissAll;

  /// No description provided for @notificationOpen.
  ///
  /// In de, this message translates to:
  /// **'Öffnen'**
  String get notificationOpen;

  /// No description provided for @itemsPriorityLow.
  ///
  /// In de, this message translates to:
  /// **'Niedrig'**
  String get itemsPriorityLow;

  /// No description provided for @itemsPriorityNormal.
  ///
  /// In de, this message translates to:
  /// **'Normal'**
  String get itemsPriorityNormal;

  /// No description provided for @itemsPriorityHigh.
  ///
  /// In de, this message translates to:
  /// **'Hoch'**
  String get itemsPriorityHigh;

  /// No description provided for @itemsStatusNotStarted.
  ///
  /// In de, this message translates to:
  /// **'Nicht begonnen'**
  String get itemsStatusNotStarted;

  /// No description provided for @itemsStatusInProgress.
  ///
  /// In de, this message translates to:
  /// **'In Bearbeitung'**
  String get itemsStatusInProgress;

  /// No description provided for @itemsStatusWaiting.
  ///
  /// In de, this message translates to:
  /// **'Wartet auf jemand anderen'**
  String get itemsStatusWaiting;

  /// No description provided for @itemsStatusDeferred.
  ///
  /// In de, this message translates to:
  /// **'Zurückgestellt'**
  String get itemsStatusDeferred;

  /// No description provided for @itemsStatusCompleted.
  ///
  /// In de, this message translates to:
  /// **'Erledigt'**
  String get itemsStatusCompleted;

  /// No description provided for @itemsContactWork.
  ///
  /// In de, this message translates to:
  /// **'Geschäftlich'**
  String get itemsContactWork;

  /// No description provided for @itemsContactHome.
  ///
  /// In de, this message translates to:
  /// **'Privat'**
  String get itemsContactHome;

  /// No description provided for @itemsContactMobile.
  ///
  /// In de, this message translates to:
  /// **'Mobil'**
  String get itemsContactMobile;

  /// No description provided for @itemsContactFax.
  ///
  /// In de, this message translates to:
  /// **'Fax'**
  String get itemsContactFax;

  /// No description provided for @itemsContactOther.
  ///
  /// In de, this message translates to:
  /// **'Sonstige'**
  String get itemsContactOther;

  /// No description provided for @itemsCollectionCalendar.
  ///
  /// In de, this message translates to:
  /// **'Kalender'**
  String get itemsCollectionCalendar;

  /// No description provided for @itemsCollectionTaskList.
  ///
  /// In de, this message translates to:
  /// **'Aufgabenliste'**
  String get itemsCollectionTaskList;

  /// No description provided for @itemsCollectionAddressBook.
  ///
  /// In de, this message translates to:
  /// **'Adressbuch'**
  String get itemsCollectionAddressBook;

  /// No description provided for @itemsReminderNone.
  ///
  /// In de, this message translates to:
  /// **'Keine'**
  String get itemsReminderNone;

  /// No description provided for @itemsReminderAtStart.
  ///
  /// In de, this message translates to:
  /// **'Zum Beginn'**
  String get itemsReminderAtStart;

  /// No description provided for @itemsReminderMinutesBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, other{{count} Minuten vorher}}'**
  String itemsReminderMinutesBefore(int count);

  /// No description provided for @itemsReminderHoursBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Stunde vorher} other{{count} Stunden vorher}}'**
  String itemsReminderHoursBefore(int count);

  /// No description provided for @itemsReminderDaysBefore.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Tag vorher} other{{count} Tage vorher}}'**
  String itemsReminderDaysBefore(int count);

  /// No description provided for @itemsAllDay.
  ///
  /// In de, this message translates to:
  /// **'Ganztägig'**
  String get itemsAllDay;

  /// No description provided for @itemsDueNoDate.
  ///
  /// In de, this message translates to:
  /// **'Ohne Datum'**
  String get itemsDueNoDate;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
