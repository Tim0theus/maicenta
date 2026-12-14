---
title: Getting started
description: Install MAICENTA, create your first profile and connect a mail account in a few minutes.
order: 1
---

## 1. Install

Download MAICENTA for Windows, macOS or Linux from the [download page](/en/download/) and install it. The beta is not code-signed yet, so Windows and macOS ask for confirmation once; the download page shows the steps.

From then on MAICENTA keeps itself up to date: on Windows and Linux an update installs with one click, on macOS the app downloads the new DMG for you.

MAICENTA is in public beta. Your profile is carried over automatically between versions, with an encrypted backup copy before every upgrade. Still keep a password-protected export (step 5) and report problems on GitHub.

## 2. Create a profile

On first start MAICENTA creates a local profile. A profile contains your accounts, settings, local calendars, tasks, contacts and notes. It is stored encrypted on your device and never leaves it unless you export it or set up sync.

Choose a strong profile password. It protects the encryption keys of your profile. MAICENTA cannot recover it for you.

## 3. Add a mail account

Open **Accounts** and enter your email address. MAICENTA tries to detect the right settings automatically:

- **Microsoft 365, Outlook.com**: sign in through Microsoft in your browser. MAICENTA uses Microsoft Graph, so it also works in tenants where IMAP is switched off.
- **Google Workspace, Gmail**: sign in with an app password that you create in your Google account. Mail is fetched over IMAP and sent over SMTP.
- **Other providers**: MAICENTA looks up known IMAP and SMTP settings. If nothing is found, enter host, port and encryption manually.

MAICENTA never stores your provider password when OAuth is available. Tokens are kept inside your encrypted profile.

See [Connecting accounts](/en/docs/accounts/) for provider details and troubleshooting.

## 4. Work offline

Messages, folders and flags are cached locally. You can read, search, flag and draft mail without a connection. Changes are queued and synchronized when you are back online.

## 5. Back up your profile

Use **Vault → Export** to create an encrypted backup of your whole profile. Import it on another device to move your workspace. Encrypted sync between devices is the next step on the roadmap.

## Getting help

- Bugs and questions: [GitHub Issues](https://github.com/Tim0theus/maicenta/issues)
- Security reports: see the [security policy](https://github.com/Tim0theus/maicenta/blob/main/SECURITY.md)
