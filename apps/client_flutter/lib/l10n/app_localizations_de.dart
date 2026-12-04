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
  String get mailDataYesterday => 'Gestern';

  @override
  String mailDataShortDate(String day, String month) {
    return '$day.$month.';
  }

  @override
  String get oauthSignInCancelled => 'Die Anmeldung wurde abgebrochen.';

  @override
  String oauthMissingClientId(String provider, String defineName) {
    return 'Dieser Build enthält noch keine OAuth-App-ID für $provider. Offizielle Builds bringen die MAICENTA-Registrierung mit; für einen eigenen Build starte mit --dart-define=$defineName=<Client-ID>.';
  }

  @override
  String oauthMissingClientSecret(String provider) {
    return 'Dieser Build enthält kein Client-Secret für $provider. Für einen eigenen Build starte mit --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<Secret>.';
  }

  @override
  String get oauthInvalidRedirectUri =>
      'Die OAuth-Redirect-URI ist für diese App ungültig.';

  @override
  String oauthInvalidCallback(String returned, String expected) {
    return 'Die OAuth-Antwort verwendete einen ungültigen Rücksprung ($returned statt $expected).';
  }

  @override
  String get oauthBrowserLaunchFailed =>
      'Der Browser für die Anmeldung ließ sich nicht öffnen.';

  @override
  String get oauthInvalidState =>
      'Die OAuth-Antwort hatte einen ungültigen Statuswert.';

  @override
  String get oauthMissingAuthorizationCode =>
      'Der OAuth-Anbieter hat keinen Autorisierungscode geliefert.';

  @override
  String get oauthTokenExchangeRejected =>
      'Der OAuth-Anbieter hat den Token-Austausch abgelehnt.';

  @override
  String get oauthIncompleteTokens =>
      'Der OAuth-Anbieter hat keinen vollständig erneuerbaren Token-Satz geliefert.';

  @override
  String get oauthBrowserTimeout =>
      'Die Anmeldung im Browser wurde nicht rechtzeitig abgeschlossen.';

  @override
  String get oauthCompletionCancelled =>
      'Die Anmeldung wurde abgebrochen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.';

  @override
  String get oauthCompletionSucceeded =>
      'Anmeldung abgeschlossen. Du kannst dieses Fenster schließen und zu MAICENTA zurückkehren.';

  @override
  String get setupDetectionMicrosoftImapTitle =>
      'Microsoft 365 klassisch (IMAP/SMTP)';

  @override
  String get setupDetectionImapPasswordTitle => 'E-Mail-Server mit Passwort';

  @override
  String get setupDetectionManualTitle => 'Servereinstellungen selbst eingeben';

  @override
  String get setupDetectionExchangeOnPremisesTitle =>
      'Lokaler Exchange-Server erkannt';

  @override
  String get setupDetectionMicrosoftGraphDescription =>
      'Anmeldung mit deinem Microsoft-Konto im Browser. Funktioniert auch, wenn dein Unternehmen den klassischen Mailabruf abgeschaltet hat.';

  @override
  String get setupDetectionMicrosoftImapDescription =>
      'Anmeldung mit deinem Microsoft-Konto, Abruf über die klassischen Mailprotokolle. Nur nötig, wenn die empfohlene Variante nicht freigegeben ist.';

  @override
  String get setupDetectionGoogleDescription =>
      'Anmeldung mit deinem Google-Konto im Browser. Kein App-Passwort nötig.';

  @override
  String get setupDetectionImapPasswordDescription =>
      'Die Server wurden automatisch erkannt. Du meldest dich mit dem Passwort deines E-Mail-Postfachs an.';

  @override
  String get setupDetectionManualDescription =>
      'Für Sonderfälle oder wenn die automatische Erkennung nichts gefunden hat.';

  @override
  String get setupDetectionExchangeOnPremisesDescription =>
      'Diese Version unterstützt lokale Exchange-Server noch nicht. Frag deine Administration nach einem IMAP-Zugang.';

  @override
  String get setupDetectionMicrosoftGraphTechnical =>
      'OAuth 2.0 mit PKCE, Microsoft Graph API (Mail.ReadWrite, Mail.Send). Keine Push-Benachrichtigungen; regelmäßiger Abgleich.';

  @override
  String get setupDetectionMicrosoftImapTechnical =>
      'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über outlook.office365.com und smtp.office365.com.';

  @override
  String get setupDetectionGoogleTechnical =>
      'OAuth 2.0 mit PKCE, IMAP und SMTP mit XOAUTH2 über imap.gmail.com und smtp.gmail.com.';

  @override
  String get setupDetectionImapPasswordTechnical =>
      'IMAP und SMTP mit Passwort. Server aus Domain-Autokonfiguration, DNS oder Providerdatenbank.';

  @override
  String get setupDetectionManualTechnical =>
      'IMAP und SMTP mit Passwort, Server manuell.';

  @override
  String get setupDetectionExchangeOnPremisesTechnical =>
      'DNS-Eintrag _autodiscover._tcp gefunden. EWS wird nicht unterstützt.';

  @override
  String setupDetectionStoredSetup(String method) {
    return 'Gespeicherte Einrichtung: $method';
  }

  @override
  String get setupDetectionMicrosoftAccountDetected =>
      'Microsoft-Konto erkannt.';

  @override
  String setupDetectionMicrosoft365Domain(String domain) {
    return 'Die Domain $domain ist bei Microsoft 365 registriert.';
  }

  @override
  String get setupDetectionGoogleAccountDetected => 'Google-Konto erkannt.';

  @override
  String get setupDetectionGoogleAppPasswordNeeded =>
      'Google-Konto erkannt. Diese Version meldet sich bei Google noch nicht im Browser an: Bitte in den Google-Kontoeinstellungen ein App-Passwort erstellen und hier als Passwort verwenden.';

  @override
  String setupDetectionServerSettingsFound(String domain, String source) {
    return 'Servereinstellungen für $domain gefunden ($source).';
  }

  @override
  String setupDetectionNoProviderDetected(String domain) {
    return 'Für $domain wurde kein Anbieter automatisch erkannt.';
  }

  @override
  String get setupDetectionGoogleDefaultServers => 'Google-Standardserver';

  @override
  String get autodiscoveryInvalidEmail => 'Die E-Mail-Adresse ist ungültig.';

  @override
  String get autodiscoveryInvalidDomain => 'Die E-Mail-Domain ist ungültig.';

  @override
  String get autodiscoverySourceDomainAutoconfig => 'Domain-Autokonfiguration';

  @override
  String get autodiscoverySourceProviderDatabase => 'Providerdatenbank';

  @override
  String get autodiscoverySourceKnownProvider => 'Bekannter Anbieter';

  @override
  String get autodiscoverySourceStandardHostNames => 'Standard-Hostnamen';

  @override
  String get autodiscoverySourceMxHint => 'DNS-MX-Hinweis';
}
