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
  String get accountSetupStoredSource => 'Gespeichert';

  @override
  String get accountSetupIdentityAndPasswordRequired =>
      'Bitte Kontoname, gültige E-Mail-Adresse und Passwort angeben.';

  @override
  String get accountSetupIdentityRequired =>
      'Bitte Kontoname und eine gültige E-Mail-Adresse angeben.';

  @override
  String get accountSetupServerFieldsRequired =>
      'Bitte alle Serverfelder und gültige Ports zwischen 1 und 65535 angeben.';

  @override
  String accountSetupDetectingProvider(String address) {
    return 'Anbieter für $address wird erkannt …';
  }

  @override
  String accountSetupDetectionFailed(String error) {
    return 'Die automatische Erkennung war nicht möglich. Bitte die Servereinstellungen manuell eingeben.\n\n$error';
  }

  @override
  String accountSetupOpeningBrowser(String provider) {
    return '$provider wird im Browser geöffnet … Fenster geschlossen? Dann „Anmeldung abbrechen“ und neu starten.';
  }

  @override
  String get accountSetupOAuthTestUnavailable =>
      'OAuth-Verbindungstest ist nicht verfügbar.';

  @override
  String get accountSetupSignedInCheckingMailbox =>
      'Anmeldung erfolgreich. Zugriff auf das Postfach wird geprüft …';

  @override
  String get accountSetupSignedInCheckingServers =>
      'Anmeldung erfolgreich. Posteingang und Postausgang werden geprüft …';

  @override
  String accountSetupProviderConnected(String provider) {
    return '$provider wurde erfolgreich verbunden.';
  }

  @override
  String get accountSetupSignInCancelled => 'Anmeldung abgebrochen.';

  @override
  String accountSetupSignInFailed(String error) {
    return 'Anmeldung fehlgeschlagen: $error';
  }

  @override
  String get accountSetupNoServersFound =>
      'Für diese Adresse wurden keine Servereinstellungen gefunden. Bitte die Server manuell eingeben.';

  @override
  String accountSetupCheckingHosts(String imapHost, String smtpHost) {
    return '$imapHost und $smtpHost werden geprüft …';
  }

  @override
  String get accountSetupConnectionVerified =>
      'Verbindung erfolgreich geprüft.';

  @override
  String accountSetupDetectedServersRejected(String error) {
    return 'Die erkannten Server haben die Anmeldung nicht bestätigt. Bitte Passwort prüfen oder die Server manuell eingeben.\n\n$error';
  }

  @override
  String get accountSetupCheckingServers =>
      'Posteingang und Postausgang werden geprüft …';

  @override
  String accountSetupConnectionFailed(String error) {
    return 'Verbindung fehlgeschlagen: $error';
  }

  @override
  String get accountSetupEditTitle => 'Konto bearbeiten';

  @override
  String get accountSetupAddTitle => 'E-Mail-Konto hinzufügen';

  @override
  String get accountSetupCancel => 'Abbrechen';

  @override
  String get accountSetupContinue => 'Weiter';

  @override
  String get accountSetupBack => 'Zurück';

  @override
  String get accountSetupSignInAndTest => 'Anmelden und testen';

  @override
  String get accountSetupTestConnection => 'Verbindung testen';

  @override
  String get accountSetupSave => 'Speichern';

  @override
  String get accountSetupAddAccount => 'Konto hinzufügen';

  @override
  String get accountSetupIdentityIntro =>
      'Gib deine E-Mail-Adresse ein. MAICENTA erkennt den passenden Zugang automatisch und schlägt ihn dir vor. Du kannst die Auswahl danach jederzeit ändern.';

  @override
  String get accountSetupAccountName => 'Kontoname';

  @override
  String get accountSetupEmailAddress => 'E-Mail-Adresse';

  @override
  String get accountSetupAdvanced => 'Erweitert';

  @override
  String get accountSetupEditServersManually => 'Server manuell anpassen';

  @override
  String get accountSetupSignInWithMicrosoft => 'Mit Microsoft anmelden';

  @override
  String get accountSetupSignInWithGoogle => 'Mit Google anmelden';

  @override
  String get accountSetupCancelSignIn => 'Anmeldung abbrechen';

  @override
  String get accountSetupSignInAgain => 'Erneut im Browser anmelden';

  @override
  String get accountSetupOAuthEditHint =>
      'Die Anmeldung öffnet den Browser deines Systems. MAICENTA sieht dein Passwort nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.';

  @override
  String get accountSetupOAuthAddHint =>
      'Die Anmeldung öffnet den Browser deines Systems. Nach der Bestätigung prüft MAICENTA den Zugriff und legt das Konto an. Dein Passwort sieht MAICENTA nie; es speichert nur die Zugangsschlüssel im verschlüsselten Profil.';

  @override
  String get accountSetupMailboxPassword => 'Passwort deines E-Mail-Postfachs';

  @override
  String accountSetupDetectedServers(
    String imapHost,
    String smtpHost,
    String source,
  ) {
    return 'Posteingang $imapHost, Postausgang $smtpHost ($source). Das Passwort wird nur an diese Server gesendet und im verschlüsselten Profil gespeichert.';
  }

  @override
  String get accountSetupPasswordOrAppPassword => 'Passwort oder App-Passwort';

  @override
  String get accountSetupKeepPasswordHint =>
      'Beim Bearbeiten kann das Passwort leer bleiben; das gespeicherte bleibt dann erhalten.';

  @override
  String get accountSetupIncomingImap => 'Posteingang (IMAP)';

  @override
  String get accountSetupImapUsername => 'IMAP-Benutzername';

  @override
  String get accountSetupOutgoingSmtp => 'Postausgang (SMTP)';

  @override
  String get accountSetupSmtpUsername => 'SMTP-Benutzername';

  @override
  String get accountSetupRecommended => 'Empfohlen';

  @override
  String get accountSetupServer => 'Server';

  @override
  String get accountSetupPort => 'Port';

  @override
  String get accountSetupSecurity => 'Sicherheit';
}
