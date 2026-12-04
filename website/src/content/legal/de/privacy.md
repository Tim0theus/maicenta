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

- **Konten:** Die App verbindet sich direkt mit den Anbietern, die du einrichtest (zum Beispiel Microsoft, Google oder dein IMAP/SMTP-Server). Die Anmeldung bei Microsoft und Google nutzt OAuth 2.0; dein Anbieter-Passwort wird nicht an uns übertragen. Zugriffstokens liegen in deinem verschlüsselten lokalen Profil.
- **Speicherung:** Mail-Cache, Kalender, Aufgaben, Kontakte und Notizen werden in einem verschlüsselten Profil auf deinem Gerät gespeichert.
- **Telemetrie:** keine. Die App sendet weder Nutzungsstatistiken noch Absturzberichte oder Kennungen an uns.
- **Update-Suche:** Höchstens einmal täglich ruft die App die Liste der Releases von GitHub ab (siehe Abschnitt 3). Dabei erhält GitHub deine IP-Adresse und eine allgemeine Programmkennung als User-Agent, aber keine Profil- oder Kontodaten. Installierst du ein Update, lädt die App das Paket ebenfalls von GitHub. Die Suche lässt sich unter Datei → Optionen abschalten und ruht im selbst gewählten Offline-Modus.
- **Optionale KI-Anbieter:** Wenn du einen externen KI-Anbieter aktivierst, werden Inhalte, die du ausdrücklich an ihn sendest, von diesem Anbieter nach seinen eigenen Bedingungen verarbeitet. Ohne deine Aktion wird nichts gesendet.

## 5. Google-Nutzerdaten

Wenn du ein Gmail- oder Google-Workspace-Konto mit „Mit Google anmelden“ verbindest, fragt MAICENTA bei Google diese Berechtigungen an:

- **`https://mail.google.com/`:** Die IMAP- und SMTP-Server von Gmail erlauben die Anmeldung nur mit dieser Berechtigung. MAICENTA nutzt sie, um deine Nachrichten und Ordner abzurufen und anzuzeigen, den Gelesen- und Nachverfolgungsstatus zu ändern, Nachrichten zwischen Ordnern und in den Papierkorb zu verschieben und die Nachrichten zu senden, die du schreibst.
- **`openid` und `email`:** um das angemeldete Google-Konto zu erkennen und seine Adresse anzuzeigen.

So geht MAICENTA mit diesen Daten um:

- **Nutzung:** Google-Nutzerdaten werden nur für die E-Mail-Funktionen verwendet, die du in der App nutzt. Sie werden nicht für Werbung, nicht für Nutzerprofile und nicht zum Entwickeln, Verbessern oder Trainieren von KI- oder Machine-Learning-Modellen verwendet.
- **Speicherung:** Nachrichten, Anhänge und Zugriffstokens liegen ausschließlich auf deinem Gerät in deinem verschlüsselten lokalen Profil. MAICENTA betreibt keinen Server, der Google-Nutzerdaten empfängt; die App spricht direkt mit den Servern von Google.
- **Weitergabe:** Wir erhalten, verkaufen oder übertragen keine Google-Nutzerdaten, und niemand bei MAICENTA kann sie lesen.
- **Löschung:** Entfernst du das Konto in MAICENTA (Datei → Kontoeinstellungen), werden seine zwischengespeicherten Nachrichten, Anhänge und Tokens von deinem Gerät gelöscht. Den Zugriff von MAICENTA kannst du jederzeit unter [https://myaccount.google.com/permissions](https://myaccount.google.com/permissions) widerrufen.

Die Nutzung und Weitergabe von Informationen, die MAICENTA über Google-APIs erhält, an andere Apps hält sich an die [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy), einschließlich der Anforderungen zur eingeschränkten Nutzung („Limited Use“).

## 6. MAICENTA Sync (geplanter Bezahldienst)

MAICENTA Sync ist noch nicht verfügbar. Mit dem Start wird dieser Abschnitt erweitert. Das geplante Design:

- Auf unseren Servern werden nur Ende-zu-Ende verschlüsselte Vault-Objekte gespeichert. Die Schlüssel bleiben auf deinen Geräten, wir können deine Daten nicht lesen.
- Wir speichern die für den Betrieb nötigen Kontodaten (E-Mail-Adresse, Abo-Status, Gerätekennungen) sowie verschlüsselte Objekte mit Größe und Zeitstempeln.
- Die Zahlung wird über einen Zahlungsanbieter als Merchant of Record abgewickelt. Wir erhalten den Abo-Status, aber keine vollständigen Zahlungsdaten.

## 7. Deine Rechte

Du hast das Recht auf Auskunft, Berichtigung, Löschung, Einschränkung der Verarbeitung, Datenübertragbarkeit und Widerspruch nach Art. 15 bis 21 DSGVO sowie das Recht auf Beschwerde bei einer Aufsichtsbehörde (Art. 77 DSGVO). Wende dich dazu an die oben genannte Adresse.

## 8. Änderungen

Wir aktualisieren diese Erklärung, wenn sich Website oder App ändern. Die aktuelle Fassung ist immer hier veröffentlicht.

Stand: 4. Dezember 2026
