<p align="center">
  <img src="assets/branding/maicenta-banner.png" alt="MAICENTA – local-first mail and productivity workspace" width="100%">
</p>

# MAICENTA

> Mail · AI · Calendar · Events · Notes · Tasks · Assistant

**The open workspace for your digital day.**

MAICENTA is a free, local-first, modular, and extensible open-source desktop
application under active development. It brings email, calendars, tasks,
contacts, notes, and optional AI assistants together in one personal workspace.

> [!IMPORTANT]
> MAICENTA is in public beta. Downloads with SHA-256 checksums, release notes,
> and the current list of known limitations are on the
> [releases page](https://github.com/Tim0theus/maicenta/releases). Profiles
> are migrated in place between versions. MAICENTA keeps an encrypted copy of
> the profile before each migration (see "Restoring a profile from before an
> update" below); a password-protected export remains the safest backup.

## Vision

MAICENTA aims to become an open, private, and user-friendly alternative to
Outlook, Thunderbird and other apps. It is designed to work without a mandatory account, web server, cloud
service, or vendor lock-in. Users should retain control of their accounts and
data and be able to export, back up, and restore their complete profile.

The initial focus is a native desktop application for Windows, macOS, and
Linux. Mobile applications may follow later. A full browser-based mail client
is not currently planned because direct, persistent IMAP and SMTP access would
require a server or self-hosted gateway.

## Principles

- Free and open source
- Local-first and offline-capable
- Privacy by design and secure by default
- No mandatory account, cloud, or web server
- Open standards and no vendor lock-in
- Modular architecture with user-controlled features
- Exportable data and portable, encrypted profiles
- Optional AI with granular permissions

## Planned modules

| Module | Purpose | Planned phase |
| --- | --- | --- |
| Mail | IMAP/SMTP accounts, offline cache, search, and identities | MVP |
| Calendar | Local and CalDAV calendars, recurring events, reminders | Phase 2 |
| Tasks | Local and CalDAV (VTODO) task lists with topics and reminders | Phase 2 |
| Contacts | Local and CardDAV address books | Phase 2 |
| Notes | Personal notes within the workspace | Later |
| Vault | Encrypted profile export, import, backup, and future sync | MVP foundation |
| Assistant | Optional local or external AI providers | Later |
| Extensions | Permission-based third-party plugins | Architecture in MVP, runtime later |

Modules are intended to be independently enabled or disabled. Disabled modules
should disappear from navigation, stop unnecessary background work, and retain
their data unless the user explicitly chooses to remove it.

## Current status

The repository contains a runnable local desktop alpha. In addition to the
offline demonstration mailbox, it can configure multiple password- or
OAuth-backed IMAP/SMTP accounts, discover their folders, progressively catalogue compact
headers from every subscribed selectable folder, download a bounded set of recent message
bodies, and send standards-oriented HTML mail with a plain-text alternative and
file attachments through SMTP. Incoming sync retains sender, recipient,
subject, date, and `BODYSTRUCTURE` attachment metadata independently from body
content, then fetches only bounded text/HTML sections and safe inline raster
resources for the recent cache. Normal attachment bytes remain on the server;
their metadata stays visible and selecting an entry fetches its validated MIME
section with `BODY.PEEK` into the user-selected destination. Later sync runs
reuse cached UID identities, update only flags for known messages, fetch new
UIDs in bounded batches, and remove cache entries that disappeared from a
selected mailbox or became invalid after a UIDVALIDITY change. Account
configuration, cached workspace data, and account credentials are stored in an
encrypted SQLCipher profile. A random profile master key is kept in the
operating-system credential store and cached only for the running app process.
Local attachment objects are encrypted and authenticated separately. Global
search first prioritizes subjects, senders, and recipients from that catalogue.
After an explicit user action it additionally covers previews, locally cached
message bodies, and attachment names. The weighted FTS5 index remains inside
the encrypted profile. Opening a header-only result while online verifies its
stored UID identity and fetches only that message's bounded display parts.
Existing alpha profiles refill previously unavailable recipient metadata
progressively without discarding already cached bodies or attachments.
When a server contains more than one catalogue batch, the desktop client
continues synchronization passes automatically while the reported remaining
count decreases. The workspace initially opens a bounded local page per folder
and can load older encrypted catalogue entries page by page; folder counters
continue to represent the complete locally known folder rather than only the
visible page.

The desktop client uses Flutter backed by a Rust core and SQLite for local
structured data. Attachments of locally composed messages are copied into a
profile-local object directory and can be saved again from the reading pane.

### Run the desktop prototype

The current prototype contains an Outlook Classic-inspired workspace. On its
first start, the Rust core creates a local SQLite profile and adds demonstration
mailboxes and messages. Later starts load the same persisted data. A stable
Flutter SDK with desktop support and a Rust toolchain are required.

The primary mail window deliberately follows a native desktop information
hierarchy rather than a web-mail shell: a light quick-access title area, flat
tabbed ribbon groups, Favorites before account folder trees, compact message
rows, a persistent reading pane, module navigation at the bottom of the folder
pane, and a classic connection/status bar.

Mail rules work like a desktop client's rules wizard (Start → Rules, or
"Create rule…" on a mail). A rule combines conditions that must all match
(text in sender, recipients, subject or message text as "contains",
"contains the word" or "is exactly"; attachment; sent to me; sent only to
me; size), exceptions that skip it, and actions: move, delete, forward,
mark as read, flag, and stop processing more rules. Rules run in the Rust
core on new inbox mail after every synchronization, each mail once, and
only on mail received after the rule was created. "Save and run now…"
applies a rule to every mail of a chosen folder after a dry-run count.
They run while MAICENTA synchronizes; they are not uploaded as server-side
rules.

Desktop drag and drop is part of that workflow. A message can be dragged onto
another folder of the same account; the local encrypted state changes
immediately and an IMAP move is queued for the next synchronization. Real
folders can be dragged into Favorites, reordered there, or dragged back onto
their account heading to remove the shortcut. The exact favorite order is
stored in the encrypted profile. Favorites also always offer "All Inboxes"
(the inboxes of every account the active space shows), "Unread Mail"
(without trash, junk and Gmail's All Mail, Starred and Important views) and "For Follow Up". A mail opened in an unread
view stays listed as read until another mail or folder is chosen. Files
dropped from Finder, Explorer, or a Linux file manager onto the compose window become attachments and follow the
same ten-file/18-MiB validation as the native file picker.

Message rows also provide an Outlook-style right-click menu for opening,
replying, forwarding, changing read and follow-up state, archiving, moving,
deleting, and moving messages into or out of the account's spam folder.
Account-local changes use the same durable IMAP operation queue as drag and
drop, so they remain available offline and synchronize when the account is
online again.

The desktop chrome, folder and message panes, dialogs, composer, and dedicated
message window support a profile-specific dark mode. It can be changed through
**Datei → Optionen → Dunkler Modus** and is restored from the encrypted profile
on the next start.

Technical IMAP paths remain unchanged for synchronization but are not exposed
as standard-folder labels. For example, `INBOX.Drafts` is presented as
**Entwürfe** on a German system and **Drafts** on an English system. MAICENTA
uses Flutter ARB localization files for this presentation layer; the folder
shell is available in German and English while migration of the remaining
prototype strings is still in progress.

The desktop interface includes a tabbed ribbon and an Outlook Classic-inspired
compose window. Its large Send command sits beside compact From/To/Cc/Bcc and
Subject rows; Message, Format Text, Insert, Options, and File tabs expose
different functional ribbon groups. The continuous HTML editor supports
font family and size, text and highlight colors, bold, italic, underline,
strike-through, alignment, lists, indentation, links, undo/redo, signatures,
attachments, importance, and direct local-plus-IMAP draft saving.

Double-clicking a message opens a dedicated classic desktop message window
with its own ribbon, detailed From/To/Cc/Bcc header, safe HTML body, attachment
actions, zoom, read/unread state, flags, reply/reply-all/forward, archive,
move, and delete commands.

The interaction alpha also supports two-stage encrypted message search, local
message filtering and sorting,
marking, archiving, moving to trash, folder creation and renaming, reading-pane
layouts and zoom, local sent items and drafts, calendar entries, tasks, contacts,
and a password-protected complete profile export/import. Composed messages,
drafts, read and flag state,
mailbox moves, custom folders, calendar entries, tasks, and contacts are written
to SQLite and survive application restarts. Local drafts reopen in the rich-text
composer with their recipients, formatting, importance, and retained local
attachments. Double-clicking an editable draft opens that composer directly;
it no longer creates an intermediate message window that has to be closed
separately. Read state, flags, archive moves,
and moves to trash for downloaded IMAP messages are placed in a persistent
queue and applied to the server during the next synchronization.
Configured online accounts also upload saved drafts immediately with IMAP
`APPEND`. Offline saves, failed uploads, edits, and removal after sending remain
in the encrypted persistent queue and retry during synchronization. Stable
draft Message-IDs make retries idempotent; replacing or removing a known server
draft uses its exact UID and UIDVALIDITY and never falls back to a global
`EXPUNGE`. Sent mail is filed in the server's sent folder with IMAP `APPEND`
unless the provider does that itself (Gmail, Microsoft); the copy kept on the
device is replaced by the server's copy, matched by Message-ID. Replies and
forwards set `\Answered` and `$Forwarded` on the original, and the reading
pane lists the conversation a mail belongs to, built from `Message-ID`,
`In-Reply-To`, `References` and Microsoft Graph's `conversationId`.

Use **Datei → Importieren/Exportieren** to create a `.maicenta-profile`
backup. A full backup includes account credentials and therefore requires an
export password of at least twelve characters. Import authenticates and stages
the backup before replacing the active profile. The password cannot be
recovered by MAICENTA. Existing alpha databases and attachment objects are
encrypted automatically on first launch; existing per-account keychain entries
are then moved into the profile vault and removed where possible.

### Restoring a profile from before an update

Before a new version changes the profile schema, MAICENTA writes a snapshot
of the database next to it, for example `maicenta.sqlite.schema-16.bak` for a
profile at schema 16. The snapshot is encrypted with the same key as the
profile and opens only on the same device and user account. The two newest
snapshots are kept. If the snapshot cannot be written, for example because
the disk is full, the profile is not migrated and stays as it was.

To go back to the state before an update:

1. Quit MAICENTA.
2. Open the profile folder:
   - macOS: `~/Library/Containers/org.maicenta.maicenta/Data/Library/Application Support/org.maicenta.maicenta/`
   - Windows: `%APPDATA%\MAICENTA contributors\MAICENTA\`
   - Linux: `~/.local/share/org.maicenta.maicenta/`
3. Move `maicenta.sqlite`, `maicenta.sqlite-wal`, and `maicenta.sqlite-shm`
   into another folder.
4. Rename the snapshot, for example `maicenta.sqlite.schema-16.bak`, to
   `maicenta.sqlite`.
5. Start the MAICENTA version that matches the snapshot. A newer version
   migrates it again and writes a new snapshot first.

Snapshots cover the database only. Attachment objects are not changed by
schema migrations.

```sh
cd apps/client_flutter
flutter pub get
flutter run -d macos    # or windows / linux
```

Open **Datei → Kontoeinstellungen → Konto hinzufügen**, enter a name and the
e-mail address, and choose **Weiter**. MAICENTA probes public, password-free
signals for the domain and recommends a setup: Microsoft 365 when the domain is
registered in Entra ID or its MX records point to Exchange Online, Google when
mail is hosted by Google, otherwise the IMAP/SMTP servers found through domain
autoconfig, DNS SRV, or the Mozilla provider database. The recommendation is
preselected but never final: every other supported method stays one click away,
for example when a company domain is registered with Microsoft 365 but the
mailbox actually lives on the company's own IMAP server. Protocol details are
shown under **Erweitert**. Saving starts the first synchronization. The mail reading pane renders downloaded MIME messages as
sanitized HTML, blocks active and remote content, and does not automatically
open external links. Reply and forward actions open a prefilled rich-text
compose window.

Microsoft 365/Exchange Online accounts sign in through the browser; Gmail
and Google Workspace accounts use IMAP and SMTP with an app password in
released builds (see the limitations below). MAICENTA opens a platform authentication session, uses an
Authorization Code flow with PKCE, validates the mailbox access, and stores
access and refresh tokens only in the encrypted profile. For Microsoft 365 the
recommended method uses the Graph API, which also works when the tenant has
disabled IMAP or SMTP AUTH; the classic IMAP/SMTP variant with XOAUTH2 remains
available as an alternative. Microsoft sign-in uses no client secret. Google
issues a secret for every desktop client and requires it even with PKCE; it is
not confidential for installed apps (RFC 8252), but it stays out of the
source: development builds pass it with
`--dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET`, and the release workflow
does not pass it at all.

Like Thunderbird or Outlook, MAICENTA identifies itself to the identity
provider with a public client ID that is compiled into the app, so users never
create their own app registration. The project's IDs live in
`apps/client_flutter/lib/features/mail/oauth_client_ids.dart`. The Microsoft
registration is a single multi-tenant Entra ID app ("Accounts in any
organizational directory and personal Microsoft accounts") with public client
flows enabled, the redirect URIs listed below, and the delegated permissions
`Mail.ReadWrite`, `Mail.Send`, `Calendars.ReadWrite`, `Contacts.ReadWrite`,
`Tasks.ReadWrite`, `offline_access`, `openid`, `profile`, `email`
(Microsoft Graph) plus `IMAP.AccessAsUser.All` and `SMTP.Send` (Office 365
Exchange Online). The Google registration is a "Desktop app" OAuth client in
the Google Cloud project `maicenta` with the scopes `openid`, `email`, and
`https://mail.google.com/`, which IMAP and SMTP with XOAUTH2 require. Whether
a work or school user may consent to these
permissions themselves is decided by their tenant's consent policy; many
organizations require a one-time admin consent for any third-party mail client,
MAICENTA included. Publisher verification of the registration removes the
"unverified publisher" notice on the consent screen and is required by tenants
that only allow verified publishers.

Forks and development builds can override the built-in IDs with their own
registrations:

```sh
flutter run -d macos \
  --dart-define=MAICENTA_MICROSOFT_OAUTH_CLIENT_ID=<public-client-id> \
  --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_ID=<public-client-id> \
  --dart-define=MAICENTA_GOOGLE_OAUTH_CLIENT_SECRET=<desktop-client-secret>
```

For Microsoft, register `com.maicenta.app://oauth2redirect` for macOS and
Android builds. On Windows and Linux, register
`http://localhost:43821/oauth2redirect`; those targets use the external
browser and a temporary loopback listener instead of an embedded WebView. A
provider-specific URI can be passed with
`--dart-define=MAICENTA_OAUTH_REDIRECT_URI=<uri>` and must also be configured
for the target platform. Google sign-in always opens the system browser and
receives the redirect on `http://127.0.0.1:<random port>/`, which Google
desktop clients accept without registering a redirect URI; on macOS this is
why the sandboxed app may accept local connections. Provider consent, tenant policy, Google verification,
and enabled IMAP/SMTP AUTH remain prerequisites outside MAICENTA.

Current account limitations are important:

- Released builds do not offer Google sign-in in the browser. Gmail's
  permission for IMAP and SMTP (`https://mail.google.com/`) is a restricted
  scope, and Google approves it for public apps only after a paid security
  assessment (CASA) that has to be renewed every year. Gmail and Google
  Workspace accounts therefore connect through IMAP and SMTP with an app
  password; the account dialog recommends this automatically and links to
  Google's page for creating one. App passwords require 2-Step Verification,
  and some Workspace administrators turn them off. Development builds that
  carry the Google desktop client secret still offer the browser sign-in for
  the test users registered in the Google Cloud project.
- Authentication supports a password/app password or OAuth 2.0 with PKCE and
  automatic refresh for Microsoft 365/Exchange Online and Google. Exchange
  Online can be connected in two ways: through its standards endpoints (IMAP
  and SMTP with XOAUTH2) or through the Microsoft Graph API for tenants where
  IMAP/SMTP AUTH is disabled. The Graph variant requires the delegated
  `Mail.ReadWrite` and `Mail.Send` permissions on the same app registration,
  synchronizes with per-folder delta queries, and has no push notifications;
  the regular polling interval applies. On-premises Exchange/EWS, shared
  mailboxes, delegation, and tenant administration are not implemented yet.
- A Microsoft account connected through Graph brings its calendars, contact
  folders, and Microsoft To Do lists along (delegated `Calendars.ReadWrite`,
  `Contacts.ReadWrite`, and `Tasks.ReadWrite`); no server address is needed.
  They synchronize in both directions with every sync pass. Accounts added
  before this version are offered a one-time new sign-in to grant the
  access. Single occurrences moved within a series show at their original
  time, series such as "every second Tuesday" show as monthly and are left
  unchanged on the server, and Graph's fixed contact slots keep at most three
  email addresses, two business and two home numbers, and one mobile number.
  Microsoft accounts connected through IMAP/SMTP do not bring calendars.
- Incoming synchronization reads every subscribed selectable folder and
  downloads up to 25 recent bounded display bodies per folder on the first
  pass, then up to 25 new or previously incomplete bodies per pass. Compact
  headers and `BODYSTRUCTURE` metadata are catalogued newest-first in batches
  of 250 and automatically continued until no older entries remain. Known
  messages receive only a flag refresh. Normal attachment sections are
  deferred. Queued read/flag changes and mailbox moves are uploaded first.
  Moves require the server's `MOVE` capability or the safe `UIDPLUS`
  copy-and-UID-expunge fallback; MAICENTA never falls back to an account-wide
  `EXPUNGE`.
- Accounts synchronize independently: a failure is reported for that account
  while successful accounts still update their local cache.
- SMTP delivery sends `multipart/alternative` plain-text and sanitized HTML.
  Up to ten user-selected files with a combined raw size of 18 MiB can be sent
  as MIME attachments. The local sent-item or draft cache retains independent
  copies of those files and exposes them through the native **Save As** dialog.
  Incoming normal attachments remain server-backed after synchronization.
  `BODYSTRUCTURE` metadata is visible in the reading pane and an individual
  file can be fetched with `BODY.PEEK` after an explicit click, subject to a
  100 MiB decoded-size limit and fresh mailbox UIDVALIDITY/UID checks.
- Calendar, tasks, and contacts are durable local records with full editors,
  recurring events, and reminders. CalDAV/CardDAV accounts synchronize
  calendars, task lists, and address books in both directions (iCalendar
  VEVENT/VTODO, vCard). Reminders appear in the app and as system
  notifications; on macOS and Windows upcoming reminders are scheduled with
  the system so they also show after the app was closed, on Linux only while
  it runs. Recurrence exceptions that change a single occurrence
  (RECURRENCE-ID) are kept on the server but not edited in MAICENTA.
  If a conditional DAV upload conflicts, MAICENTA keeps the local version as
  a separate local-only record named `… (DAV-Konfliktkopie)` before accepting
  the server version. Open the local calendar, task list, or contacts to review
  it, manually transfer any wanted changes to the synchronized record, then
  delete the recovery copy. Its reminders and recurrence are preserved too.
  The conflict warning remains until that copy is deleted, including across
  failed syncs and restarts. A copy whose content matches the server version
  its original receives on the next pull holds nothing new and is deleted
  automatically; reminder settings are not compared, because Outlook switches
  a reminder off when it is closed there. Closing a reminder of a Microsoft 365 event or task is
  local state and is not uploaded, since Graph keeps no record of it. Copies are never uploaded automatically and
  survive removal of the original remote collection or account.
- Safe inline `cid:` PNG, JPEG, and GIF resources are resolved fully offline;
  sender-provided data URLs remain blocked. Display-part synchronization is
  bounded and reports an explicit warning when a declared section is missing,
  unsupported, or over its safety limit. Completed mailboxes use persisted
  UIDNEXT checkpoints for new-message ranges. Servers advertising CONDSTORE
  additionally use HIGHESTMODSEQ/CHANGEDSINCE for flag deltas. Persistent
  profiles synchronize silently at startup, every five minutes while active,
  and after the app resumes. While a real IMAP folder is open, servers
  advertising RFC 2177 IDLE can trigger that background synchronization
  immediately; unsupported servers retain polling. The next synchronization after a checkpoint
  becomes 15 minutes old performs a complete
  `UID SEARCH ALL` safety reconciliation. On servers advertising QRESYNC,
  `VANISHED` deltas remove generation-matched local messages and attachments
  immediately; the periodic reconciliation remains as a defensive fallback.
  An on-demand body fetch that finds a vanished UID also removes that stale
  local catalogue entry and its cached attachments immediately.
  Detailed per-message progress,
  cancellation, additional inline formats, permanent
  deletion, remote folder creation/renaming, and automatic full-history body or
  attachment caching are not implemented yet.

SQLCipher is built with its vendored OpenSSL backend so profile encryption uses
the same database layer on all supported desktop platforms. A typical
Linux development system still needs the standard C/C++ build toolchain and
`pkg-config`.

### Validate the workspace

```sh
cargo fmt --all -- --check
cargo test --locked --workspace --all-targets
cargo clippy --locked --workspace --all-targets -- -D warnings

cd apps/client_flutter
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

The same checks run for pushes and pull requests through GitHub Actions.

## Roadmap

See the public [roadmap](ROADMAP.md) for the complete, living plan.

1. Initialize the monorepo and development environment.
2. Run the Flutter application on Windows, macOS, and Linux.
3. Connect the Rust core and create the local profile and database schema.
4. Harden IMAP/SMTP synchronization, OAuth, retries, and server-side state.
5. Add progress and cancellation, additional safe inline formats, and advanced
   identities.
6. Add identities, signature management, and provider-specific setup help.
7. Harden the encrypted profile vault with an optional independent recovery
   key and broader corruption/recovery testing.
8. Stabilize the MVP with tests, error handling, and an initial alpha release.
9. Expand into calendar, tasks, contacts, extensions, and optional AI.

## Architecture

The planned component boundaries, storage model, security rules, protocols, and
repository layout are documented in [ARCHITECTURE.md](ARCHITECTURE.md).

The versioned logo, wordmark, and banner files live in
[`assets/branding`](assets/branding/README.md). Application and platform icons
are derived from the canonical symbol stored there.

## Contributing

Ideas, bug reports, documentation, and focused code contributions are welcome.
See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, validation, and pull-request
guidance, and [SECURITY.md](SECURITY.md) for private vulnerability reports.

Please do not include passwords, OAuth tokens, API keys, private keys, recovery
keys, personal profiles, or local databases in commits or issue reports.

## Support the project

MAICENTA is free and open source. If you would like to support its development,
you can use one of the voluntary funding options below.

| Method | Details |
| --- | --- |
| Bank transfer | `Timm Sebastian Beckmann IBAN: DE48202208000044244886 BIC: SXPYDEHHXXX` |
| PayPal | `paypal.me/Tim0theus` |
| Patreon | `patreon.com/maicenta` |

Support is voluntary and does not purchase control over the roadmap. Essential
features and security updates will not be placed behind a supporter paywall.
Payments should be understood as project support, not as tax-deductible
donations unless explicitly stated otherwise.

## Security

Security and privacy are core design requirements. MAICENTA sanitizes HTML
email and controls remote content. Structured local data is protected at rest
by SQLCipher, attachment objects use authenticated encryption, and the
operating-system credential store contains one random key per profile rather
than individual account passwords. Complete profile backups wrap that key with
an Argon2id-derived export key. Plugin isolation and independent recovery keys
remain planned.

Mail rendering is deliberately independent of the Outlook-inspired interface.
The Rust core parses RFC 5322/MIME messages, decodes transfer encodings and
character sets, sanitizes HTML using HTML5 parsing rules, preserves common safe
email layouts, and blocks remote images by default. This avoids coupling the
viewer to Outlook's historical HTML renderer while retaining a plain-text
fallback for malformed or incompatible messages.

Please do not report security vulnerabilities in public issues. Use GitHub's
[private vulnerability reporting](https://github.com/Tim0theus/maicenta/security/advisories/new);
[SECURITY.md](SECURITY.md) describes scope, supported versions, and response
times.

## License

MAICENTA is licensed under the [Mozilla Public License 2.0](LICENSE).
Commercial use of the community edition is permitted under the license. MPL
copyleft applies at the file level, allowing separate plugins to use their own
compatible licensing terms.

The license does not grant rights to project names, trademarks, service marks,
or logos. The MAICENTA name is provisional and has not yet received final
trademark clearance.
