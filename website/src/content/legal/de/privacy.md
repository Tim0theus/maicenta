---
title: Datenschutzerklärung
description: Wie maicenta.com und die MAICENTA-Desktop-App mit personenbezogenen Daten umgehen.
---

## Verantwortlicher

Timotheus Technology
Timm Beckmann
Mozartstraße 2
82256 Fürstenfeldbruck, Deutschland
E-Mail: [kontakt@maicenta.com](mailto:kontakt@maicenta.com)

## Die Kurzfassung

- Diese Website setzt keine Cookies und nutzt keine Analyse-Tools, keine Tracking-Pixel und keine eingebetteten Schriften oder Skripte von Dritten.
- Die MAICENTA-Desktop-App sendet keine Telemetrie. Sie verbindet sich nur mit den Mail- und Kalenderanbietern, die du selbst einrichtest, und – abschaltbar – einmal täglich mit GitHub, um nach Updates zu suchen.
- Wir verarbeiten nur Daten, die technisch zur Auslieferung dieser Website nötig sind, sowie das, was du uns bei einer Kontaktaufnahme schickst.

## 1. Hosting und Server-Logs

Diese Website ist eine statische Seite und wird über einen Hosting- und Content-Delivery-Anbieter ausgeliefert:

Cloudflare, Inc., 101 Townsend St, San Francisco, CA 94107, USA (Cloudflare Workers)

Beim Aufruf der Seite verarbeitet der Anbieter Verbindungsdaten, die zur Auslieferung technisch erforderlich sind: IP-Adresse, Datum und Uhrzeit des Zugriffs, aufgerufene URL, HTTP-Status, übertragene Datenmenge, Referrer, Browser und Betriebssystem. Die Verarbeitung dient der sicheren Bereitstellung der Website und der Missbrauchserkennung (Art. 6 Abs. 1 lit. f DSGVO). Der Anbieter speichert Logs für einen begrenzten Zeitraum gemäß seiner eigenen Aufbewahrungsrichtlinie. Übermittlungen in die USA sind durch das EU-US Data Privacy Framework und Standardvertragsklauseln abgesichert.

## 2. Kontaktaufnahme

Wenn du uns per E-Mail kontaktierst, verarbeiten wir die von dir übermittelten Daten zur Bearbeitung deiner Anfrage (Art. 6 Abs. 1 lit. b und f DSGVO). Wir löschen die Korrespondenz, sobald sie nicht mehr erforderlich ist und keine gesetzlichen Aufbewahrungsfristen entgegenstehen.

## 3. GitHub

Downloads, Issues und Quellcode werden auf GitHub gehostet (GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, USA). Wenn du einem Link zu GitHub folgst, gilt die Datenschutzerklärung von GitHub: [https://docs.github.com/site-policy/privacy-policies](https://docs.github.com/site-policy/privacy-policies).

## 4. Die MAICENTA-Desktop-App

Die App verarbeitet deine Daten ausschließlich auf deinem Gerät.

- **Konten:** Die App verbindet sich direkt mit den Anbietern, die du einrichtest (zum Beispiel Microsoft, Google oder dein IMAP/SMTP-Server). Die Anmeldung bei Microsoft nutzt OAuth 2.0, bei Google und anderen IMAP/SMTP-Anbietern ein Passwort oder App-Passwort. Zugangsdaten werden nicht an uns übertragen; Zugriffstokens und Passwörter liegen in deinem verschlüsselten lokalen Profil.
- **Speicherung:** Mail-Cache, Kalender, Aufgaben, Kontakte und Notizen werden in einem verschlüsselten Profil auf deinem Gerät gespeichert.
- **Telemetrie:** keine. Die App sendet weder Nutzungsstatistiken noch Absturzberichte oder Kennungen an uns.
- **Update-Suche:** Höchstens einmal täglich ruft die App die Liste der Releases von GitHub ab (siehe Abschnitt 3). Dabei erhält GitHub deine IP-Adresse und eine allgemeine Programmkennung als User-Agent, aber keine Profil- oder Kontodaten. Installierst du ein Update, lädt die App das Paket ebenfalls von GitHub. Die Suche lässt sich unter Datei → Optionen abschalten und ruht im selbst gewählten Offline-Modus.
- **Fehlerprotokoll:** Fehler, auf die die App stößt, schreibt sie mit Versionsnummer und technischem Ablauf in die Datei `logs/errors.log` im Programmdatenordner auf deinem Gerät. Die Datei wird nicht übertragen; du entscheidest, ob du sie etwa für einen Fehlerbericht weitergibst.
- **KI-Zugriff (MCP):** Standardmäßig aus. Schaltest du ihn unter Optionen → „KI-Zugriff“ ein, stellt MAICENTA die von dir ausgewählten Konten über das Model Context Protocol bereit, ausschließlich auf deinem eigenen Rechner (`127.0.0.1`) und nur für Programme, die das von dir erzeugte Token kennen. Diese Programme, etwa Claude, ChatGPT oder Codex, können dann Ordner, Mails, Mailtexte und Anhangsnamen der freigegebenen Konten lesen und, soweit du es pro Konto erlaubst, Mails markieren, verschieben und Entwürfe anlegen; Mails senden oder endgültig löschen können sie nicht. Aufgaben gibst du getrennt davon frei, ebenfalls standardmäßig aus: nur zum Lesen, zum Bearbeiten oder zusätzlich zum Löschen. Was eine KI-App mit den gelesenen Inhalten macht, etwa ob sie sie an die Server ihres Anbieters überträgt, bestimmt allein diese App nach den Bedingungen ihres Anbieters – nicht wir. MAICENTA protokolliert jeden Zugriff lokal; „Zugriff sofort trennen“ beendet ihn. Das gilt auch für Gmail- und Google-Workspace-Konten, wenn du sie freigibst.

## 5. Gmail- und Google-Workspace-Konten

Veröffentlichte Versionen von MAICENTA nutzen keine Google-APIs und keine Anmeldung mit Google (OAuth). Gmail- und Google-Workspace-Konten verbinden sich wie jedes andere Postfach über IMAP und SMTP, angemeldet mit einem App-Passwort, das du in deinem Google-Konto erstellst.

- **Nutzung:** Nachrichten und Ordner werden nur abgerufen, um sie dir in der App anzuzeigen und die Aktionen auszuführen, die du auslöst (lesen, markieren, verschieben, löschen, senden). Sie werden nicht für Werbung, nicht für Nutzerprofile und nicht zum Trainieren von KI- oder Machine-Learning-Modellen verwendet.
- **Speicherung und Schutz:** Die Verbindung zu Google ist mit TLS verschlüsselt. Nachrichten, Anhänge und das App-Passwort liegen ausschließlich auf deinem Gerät in deinem verschlüsselten lokalen Profil. MAICENTA betreibt keinen Server, der diese Daten empfängt.
- **Weitergabe:** Wir erhalten, verkaufen oder übertragen keine dieser Daten. Es entstehen auch keine zusammengefassten oder anonymisierten Auswertungen.
- **Löschung:** Entfernst du das Konto in MAICENTA (Datei → Kontoeinstellungen), werden seine zwischengespeicherten Nachrichten, Anhänge und Zugangsdaten von deinem Gerät gelöscht. Das App-Passwort kannst du jederzeit unter [https://myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords) widerrufen.

## 6. MAICENTA Sync (geplanter Bezahldienst)

MAICENTA Sync ist noch nicht verfügbar. Mit dem Start wird dieser Abschnitt erweitert. Das geplante Design:

- Auf unseren Servern werden nur Ende-zu-Ende verschlüsselte Vault-Objekte gespeichert. Die Schlüssel bleiben auf deinen Geräten, wir können deine Daten nicht lesen.
- Wir speichern die für den Betrieb nötigen Kontodaten (E-Mail-Adresse, Abo-Status, Gerätekennungen) sowie verschlüsselte Objekte mit Größe und Zeitstempeln.
- Die Zahlung wird über einen Zahlungsanbieter als Merchant of Record abgewickelt. Wir erhalten den Abo-Status, aber keine vollständigen Zahlungsdaten.

## 7. Deine Rechte

Du hast das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung der Verarbeitung, Datenübertragbarkeit und Widerspruch nach Art. 15 bis 21 DSGVO sowie das Recht auf Beschwerde bei einer Aufsichtsbehörde (Art. 77 DSGVO). Wende dich dazu an die oben genannte Adresse.

## 8. Änderungen

Wir aktualisieren diese Erklärung, wenn sich Website oder App ändern. Die aktuelle Fassung ist immer hier veröffentlicht.

Stand: 29. Dezember 2026
