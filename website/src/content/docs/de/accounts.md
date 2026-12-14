---
title: Konten verbinden
description: Wie MAICENTA sich bei Microsoft, Google und klassischen IMAP/SMTP-Anbietern anmeldet, und was zu tun ist, wenn es nicht klappt.
order: 2
---

## So funktioniert die Anmeldung

MAICENTA ist als offizieller Client bei Microsoft und Apple registriert. Wo MAICENTA die Anmeldung mit OAuth 2.0 unterstützt, öffnet MAICENTA deinen Browser, du meldest dich direkt beim Anbieter an, und MAICENTA erhält nur ein Zugriffstoken. Dein Passwort wird nie in MAICENTA eingegeben oder gespeichert.

Alle Tokens und Zugangsdaten liegen in deinem verschlüsselten Profil auf deinem Gerät.

## Microsoft 365 und Outlook.com

MAICENTA spricht mit Microsoft über die Microsoft-Graph-API. Das funktioniert für private Outlook.com-Konten ebenso wie für Geschäfts- und Schulkonten, auch in Tenants, in denen IMAP und SMTP AUTH per Richtlinie deaktiviert sind.

Heute unterstützt: Delta-Synchronisation pro Ordner, Lesen und Durchsuchen von Mails, Anhänge, Gelesen- und Markierungsänderungen, Verschieben von Nachrichten, serverseitige Entwürfe und Versand.

Wenn deine Organisation Drittanbieter-Apps einschränkt, muss ein Administrator MAICENTA möglicherweise einmalig freigeben.

## Google Workspace und Gmail

MAICENTA verbindet sich mit Gmail über IMAP zum Lesen und SMTP zum Senden und meldet sich dabei mit einem **App-Passwort** an. Das ist ein eigenes, 16-stelliges Passwort nur für MAICENTA; dein Google-Passwort gibst du nie ein.

So richtest du es ein:

1. Schalte in deinem Google-Konto die [Bestätigung in zwei Schritten](https://myaccount.google.com/signinoptions/twosv) ein, falls sie noch aus ist.
2. Öffne [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords), gib einen Namen wie „MAICENTA“ ein und klicke auf **Erstellen**. Der Einrichtungsassistent in MAICENTA hat dafür auch einen Knopf.
3. Gib in MAICENTA deine Gmail-Adresse ein und füge das angezeigte App-Passwort als Passwort ein. Die Leerzeichen darin spielen keine Rolle.

Das App-Passwort kannst du jederzeit auf derselben Google-Seite widerrufen; MAICENTA verliert dann sofort den Zugriff.

Gut zu wissen:

- Bei Google-Workspace-Konten kann der Administrator App-Passwörter abschalten. Dann hilft nur eine Freigabe durch ihn.
- Mit dem „Erweiterten Sicherheitsprogramm“ von Google gibt es keine App-Passwörter.
- Warum keine Anmeldung mit Google im Browser? Google gibt den dafür nötigen Gmail-Zugriff an öffentliche Apps nur nach einer kostenpflichtigen Sicherheitsprüfung frei, die jedes Jahr erneuert werden muss. Für eine kostenlose App ist das derzeit nicht tragbar.

## Andere IMAP/SMTP-Anbieter

Gib deine E-Mail-Adresse ein, und MAICENTA sucht bekannte Servereinstellungen. Wird dein Anbieter nicht erkannt, trägst du ein:

- IMAP-Host, Port und Verschlüsselung (meist Port 993 mit TLS)
- SMTP-Host, Port und Verschlüsselung (meist Port 465 mit TLS oder 587 mit STARTTLS)
- Deinen Benutzernamen und ein App-Passwort, falls dein Anbieter eines anbietet

Anbieter, die OAuth verlangen, aber noch nicht nativ unterstützt werden, findest du in der [Roadmap](https://github.com/Tim0theus/maicenta/blob/main/ROADMAP.md).

## Fehlersuche

**Das Browserfenster schließt sich, aber MAICENTA macht nicht weiter.**
Stelle sicher, dass MAICENTA noch läuft und keine Firewall die lokale Weiterleitung blockiert. Versuche die Anmeldung erneut.

**Ordner erscheinen, aber es werden keine Nachrichten geladen.**
MAICENTA lädt zuerst die neuesten Nachrichten jedes Ordners und holt ältere bei den nächsten Synchronisierungen nach; die Statusleiste zeigt, was noch aussteht. Öffne einen Ordner, um seine aktuellen Nachrichten sofort zu laden.

**Ich habe mein Passwort beim Anbieter geändert.**
Entferne das Konto und füge es erneut hinzu. Vorhandene lokale Daten bleiben erhalten.

Alles andere: Eröffne ein Issue auf [GitHub](https://github.com/Tim0theus/maicenta/issues) mit dem Namen des Anbieters und der genauen Fehlermeldung. Bitte niemals Tokens oder Passwörter einfügen.
