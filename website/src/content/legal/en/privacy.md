---
title: Privacy policy
description: How maicenta.com and the MAICENTA desktop app handle personal data.
---

## Controller

Timotheus Technology
Timm Beckmann
Mozartstraße 2
82256 Fürstenfeldbruck, Germany
Email: [kontakt@maicenta.com](mailto:kontakt@maicenta.com)

## The short version

- This website sets no cookies and uses no analytics, no tracking pixels and no embedded third-party fonts or scripts.
- The MAICENTA desktop app sends no telemetry. It only connects to the mail and calendar providers you configure yourself and, unless you turn it off, to GitHub once a day to look for updates.
- We only process data that is technically necessary to deliver this website, plus what you send us when you contact us.

## 1. Hosting and server logs

This website is a static site delivered by a hosting and content delivery provider:

Cloudflare, Inc., 101 Townsend St, San Francisco, CA 94107, USA (Cloudflare Workers)

When you visit the site, the provider processes connection data that is technically necessary to deliver the pages: IP address, date and time of the request, requested URL, HTTP status, transferred data volume, referrer, browser and operating system. This data is processed to deliver the website securely and to detect abuse (Art. 6 (1) (f) GDPR). The provider stores logs for a limited period according to its own retention policy. Transfers to the USA are covered by the EU-US Data Privacy Framework and standard contractual clauses.

## 2. Contacting us

If you contact us by email, we process the data you provide to handle your request (Art. 6 (1) (b) and (f) GDPR). We delete the correspondence when it is no longer needed and no statutory retention period applies.

## 3. GitHub

Downloads, issues and source code are hosted on GitHub (GitHub, Inc., 88 Colin P Kelly Jr St, San Francisco, CA 94107, USA). When you follow a link to GitHub, GitHub's privacy statement applies: [https://docs.github.com/site-policy/privacy-policies](https://docs.github.com/site-policy/privacy-policies).

## 4. The MAICENTA desktop app

The app processes your data exclusively on your device.

- **Accounts:** the app connects directly to the providers you configure (for example Microsoft, Google or your IMAP/SMTP server). Sign-in with Microsoft uses OAuth 2.0; Google and other IMAP/SMTP providers use a password or app password. Credentials are never transmitted to us; access tokens and passwords are stored in your encrypted local profile.
- **Storage:** mail cache, calendars, tasks, contacts and notes are stored in an encrypted profile on your device.
- **Update check:** at most once a day the app fetches the list of releases from GitHub (see section 3). GitHub receives your IP address and a generic program user agent, but no profile or account data. When you install an update, the app downloads the package from GitHub as well. The check can be turned off under File → Options and pauses while you have switched to offline mode.
- **Error log:** errors the app runs into are written, with the version number and a technical trace, to the file `logs/errors.log` in the app's support directory on your device. The file is never transmitted; you decide whether to share it, for example in a bug report.
- **AI access (MCP):** off by default. If you turn it on under Options → "KI-Zugriff", MAICENTA serves the accounts you choose through the Model Context Protocol, only on your own computer (`127.0.0.1`) and only to programs that know the token you generated. These programs, such as Claude, ChatGPT or Codex, can then read folders, mail, mail text and attachment names of the shared accounts and, where you allow it per account, flag and move mail and write drafts; they can never send mail or delete it permanently. Tasks are shared separately and are also off by default: for reading only, for editing, or for deleting as well. What an AI app does with what it reads, for example whether it transfers it to its provider's servers, is decided by that app under its provider's terms, not by us. MAICENTA logs every access locally, and "Zugriff sofort trennen" ends it. This also applies to Gmail and Google Workspace accounts you share.

## 5. Gmail and Google Workspace accounts

Released versions of MAICENTA use no Google APIs and no "Sign in with Google" (OAuth). Gmail and Google Workspace accounts connect like any other mailbox, over IMAP and SMTP, signed in with an app password that you create in your Google account.

- **Use:** messages and folders are fetched only to show them to you in the app and to carry out the actions you trigger (read, flag, move, delete, send). They are not used for advertising, to build user profiles, or to train AI or machine-learning models.
- **Storage and protection:** the connection to Google is encrypted with TLS. Messages, attachments and the app password are stored only on your device, in your encrypted local profile. MAICENTA operates no server that receives this data.
- **Sharing:** we never receive, sell, or transfer any of this data, and no aggregated or anonymized data is derived from it.
- **Deletion:** removing the account in MAICENTA (File → Account settings) deletes its cached messages, attachments, and credentials from your device. You can revoke the app password at any time at [https://myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords).

## 6. MAICENTA Sync (planned paid service)

MAICENTA Sync is not yet available. When it launches, this section will be extended. The planned design is:

- Only end-to-end encrypted vault objects are stored on our servers. Encryption keys stay on your devices, so we cannot read your data.
- We store the account data needed to operate the service (email address, subscription status, device identifiers) and encrypted objects with size and timestamps.
- Payment is processed by a payment provider acting as merchant of record. We receive subscription status but no full payment details.

## 7. Your rights

You have the right to access, rectification, erasure, restriction of processing, data portability and objection under Art. 15 to 21 GDPR, and the right to lodge a complaint with a supervisory authority (Art. 77 GDPR). Contact us at the address above.

## 8. Changes

We update this policy when the website or the app changes. The current version is always published here.

Last updated: 29 December 2026
