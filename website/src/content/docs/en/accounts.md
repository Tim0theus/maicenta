---
title: Connecting accounts
description: How MAICENTA signs in to Microsoft, Google and classic IMAP/SMTP providers, and what to do when it does not work.
order: 2
---

## How sign-in works

MAICENTA is registered as an official client with Microsoft and Apple. Wherever MAICENTA supports OAuth 2.0 sign-in, MAICENTA opens your browser, you sign in with the provider directly, and MAICENTA only receives an access token. Your password is never typed into or stored by MAICENTA.

All tokens and credentials are stored inside your encrypted profile on your device.

## Microsoft 365 and Outlook.com

MAICENTA talks to Microsoft through the Microsoft Graph API. This works for personal Outlook.com accounts as well as work and school accounts, including tenants where IMAP and SMTP AUTH are disabled by policy.

Supported today: per-folder delta synchronization, reading and searching mail, attachments, read and flag changes, moving messages, server-side drafts and sending.

If your organization restricts third-party apps, an administrator may need to grant consent for MAICENTA once.

## Google Workspace and Gmail

MAICENTA connects to Gmail over IMAP for reading and SMTP for sending and signs in with an **app password**: a separate 16-character password just for MAICENTA. You never enter your Google password.

To set it up:

1. Turn on [2-Step Verification](https://myaccount.google.com/signinoptions/twosv) in your Google account if it is still off.
2. Open [myaccount.google.com/apppasswords](https://myaccount.google.com/apppasswords), enter a name such as "MAICENTA" and click **Create**. MAICENTA's account dialog has a button for this page too.
3. Enter your Gmail address in MAICENTA and paste the app password shown as the password. The spaces in it do not matter.

You can revoke the app password on the same Google page at any time; MAICENTA loses access immediately.

Good to know:

- Google Workspace administrators can turn app passwords off. In that case only your administrator can help.
- Accounts in Google's Advanced Protection Program cannot create app passwords.
- Why no "Sign in with Google" in the browser? Google grants the Gmail access this needs to public apps only after a paid security assessment that has to be renewed every year. For a free app that is not viable at the moment.

## Other IMAP/SMTP providers

Enter your email address and MAICENTA looks up known server settings. If your provider is not recognized, enter:

- IMAP host, port and encryption (usually port 993 with TLS)
- SMTP host, port and encryption (usually port 465 with TLS or 587 with STARTTLS)
- Your username and an app password if your provider offers one

Providers that require OAuth but are not yet supported natively are listed in the [roadmap](https://github.com/Tim0theus/maicenta/blob/main/ROADMAP.md).

## Troubleshooting

**The browser window closes but MAICENTA does not continue.**
Make sure the MAICENTA app is still running and that no firewall blocks the local redirect. Try the sign-in again.

**Folders appear but no messages load.**
MAICENTA loads the newest messages of each folder first and fetches older ones over the next synchronizations; the status bar shows what is still pending. Open a folder to load its recent messages right away.

**I changed my password at the provider.**
Remove and re-add the account. Existing local data is kept.

Anything else: open an issue on [GitHub](https://github.com/Tim0theus/maicenta/issues) with the provider name and the exact error message. Please never paste tokens or passwords.
