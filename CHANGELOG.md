# Changelog

All notable changes to MAICENTA are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/); versions follow
[Semantic Versioning](https://semver.org/). The release workflow copies the
section of the tagged version into the GitHub Release notes.

## [Unreleased]

## [0.1.0-beta.6] - 2026-12-31

### Added

- **Topics for tasks.** A task can be filed under any number of topics, such
  as House or Tax. The task module lists them in color with their open
  tasks; choosing one shows only its tasks and files new ones under it. The
  editor suggests the topics in use. Topics are the categories of CalDAV
  tasks and Microsoft To Do and synchronize with them.
- **Grouping and sorting tasks.** The task list can be divided by due date,
  topic, priority or status, or not at all, and sorted by due date,
  priority, subject or start in either direction.
- **Tasks for AI apps.** Options → "KI-Zugriff" can share the tasks in three
  steps: reading, editing, and deleting as well. It is off until the user
  chooses otherwise. Depending on the step, AI apps can list, filter, sort
  and read tasks, create, change and complete them, file them under topics,
  move them between lists and delete them. Every access is logged.
- **Favorites in the folder menu.** A right click on a folder adds it to the
  favorites or removes it, in the account's tree as well as in the favorites
  list. Dragging still works.
- **Arranging the accounts.** Drag an account's heading in the folder pane to
  another place, or use "Nach oben verschieben" and "Nach unten verschieben"
  in its menu. The local area can be moved as well. Senders and the account
  settings follow the same order, and new mail is sent from the first account
  unless another sender is chosen.
- **AI apps can open attachments** of the mail accounts shared with them, not
  only see their names. Text and pictures are returned directly; every file,
  such as a PDF, can be downloaded from an address on this computer that
  expires after 15 minutes. Files MAICENTA does not hold are fetched from the
  server only if fetching is allowed. Opening an attachment is logged.

### Changed

- **New mail comes first.** The inbox of every account is fetched on its own
  and shown at once. It no longer waits for other accounts, other folders,
  calendars or the download of offline mail.
- **Every inbox is watched**, not only the open folder, and also while the
  window is in the background. Servers that support IMAP IDLE announce new
  mail; Exchange and other servers without it are asked every minute instead
  of every five.
- **Accounts synchronize side by side**, so a slow server holds up only its
  own account.
- **Replies and forwards name the original's details** above its text: not
  only sender and subject, but also date, recipients and copy recipients.
  Blind copy recipients are never passed on.

### Fixed

- **A dead connection no longer stalls the synchronization** for up to ten
  minutes, for example after sleep or a change of network. An IMAP server
  that stays silent for a minute counts as unreachable.
- **Mail arriving between two waits for the server** is noticed right away
  instead of with the next full synchronization.

## [0.1.0-beta.5] - 2026-12-30

### Fixed

- **The workspace no longer disappears after a double click.** A second click
  on a button that closes a dialog, such as "Schließen" in the reminder
  window, could close the main window's content as well and leave an empty
  window until the next start. Dialogs now only ever close themselves.
- **Moving quickly across links in a mail** no longer damages the display of
  the link target.

## [0.1.0-beta.4] - 2026-12-29

### Fixed

- **Server searches respect account boundaries.** An Exchange account is only
  contacted when the selected folders contain its uncached mail. An empty
  search scope no longer becomes a search of the whole profile.

## [0.1.0-beta.3] - 2026-12-29

### Added

- **Floating windows.** Mail opened by double click, the composer and
  drafts, tasks, appointments and contacts open in windows that float
  above the workspace instead of blocking it. Several can be open at once;
  each can be moved by its title, resized at its edges, maximized by a
  double click and minimized into a bar below the workspace, from which a
  click brings it back as it was. The item already open in a window comes
  to the front instead of opening twice, and Escape or the red close button
  closes a window the way its own Cancel does, so the composer still asks
  about the draft.
- **AI access.** In Options → "KI-Zugriff", AI apps such as Claude,
  ChatGPT or Codex can be allowed to read chosen mail accounts through the
  Model Context Protocol. MAICENTA serves them on `127.0.0.1` only and asks
  for a token that can be copied, shown and replaced. Clients can list
  accounts and folders, list and search mail and read a mail's text and
  attachment names. Per shared account the user may also let them mark mail
  read, unread or flagged, move it between the account's folders and write
  drafts, with files attached; only the tools for allowed changes are offered, and nothing is
  ever sent or deleted for good. For an attachment the client gets a
  one-time address on this computer to upload the file to, up to 18 MiB per
  draft; MAICENTA opens no file paths itself. Their changes show in the window at once
  and reach the server with the next synchronization. On request, mail text
  MAICENTA does not hold yet is fetched from the server while the app is
  online. The dialog gives the setup for the ChatGPT desktop app and Codex,
  Claude Code and Claude Desktop, logs every access and change, and
  "Zugriff sofort trennen" turns it off.
- **Recipient suggestions.** Typing a name or address into To, Cc or Bcc
  suggests addresses mail went to before and the addresses of contacts;
  arrow keys, Enter or Tab and a click pick one. Sent mail adds its
  recipients to the suggestions, which start from the mail already in the
  sent folders and stay in the encrypted profile. The X next to an address
  removes it until mail goes to it again.
- **Error log.** Errors the app runs into are written to
  `logs/errors.log` in its support directory, with the version that ran and
  the stack of each error, so a failure can be traced after the fact. An
  error that repeats is written once a minute with how often it occurred;
  the file stays on this device and is moved aside at 1 MB.
- **Join online meetings from the event window.** When an event's location or
  description holds a Microsoft Teams, Zoom, Google Meet, Webex, or GoTo join
  link, the window shows a "Teilnehmen" button that opens it.
- **Open attachments while writing a mail.** A click on an attachment in the
  compose window, such as one carried along by a forward, opens a copy of it
  in the default app, so changes made there do not alter what is sent.
- **Keep mail available offline.** Each mail account has an "Offline
  verfügbar" setting in the account settings: the text of every mail from the
  last month, three months (the default), twelve months, or of all mail is
  downloaded to this device, newest first, and optionally the attachments as
  well. The download runs in short steps after each synchronization over the
  account's single connection, the status bar shows how much is left, and
  attachments larger than 100 MiB stay on the server until opened.

### Changed

- **Flutter 3.50 and material_ui.** The client builds with Flutter 3.50.3
  and takes its Material widgets, theme and localizations from the
  `material_ui` package, which replaces the deprecated
  `package:flutter/material.dart`. The compose editor and the mail view keep
  the app's colors, also in dark mode.
- **Search finds mail by its text, as Outlook does.** The search field now
  looks at the text and attachment names of every mail right away, not only
  at subject, sender, and recipients; the extra button for that is gone.
  Mail older than an account keeps offline has only its header on this
  device, so the search then asks the mail servers about it: their newest
  matches are downloaded and listed with the others, and a strip above the
  results offers to load further ones.
- **Mail loads newest first and opens without waiting.** When more mail
  arrived than one synchronization downloads, the newest now gets its text
  first instead of the oldest, and later passes fill in the text of the newest
  200 mails of each folder that were listed with their header only. Opening a
  mail without text fetches it right away, alongside marking it read, and the
  reading pane and message window show that it is loading instead of saying
  there is no text.
- **A new account shows its folders first.** Its first synchronization only
  lists the folders, the next fetches the inbox, and new accounts go before
  the others.
- **The event window uses the width of the app window.** Up to 1100 pixels
  wide, it puts start and end, and repetition and reminder, side by side and
  gives the description more room.

### Fixed

- **Windows: "MSVCP140.dll was not found".** On computers without the
  Microsoft Visual C++ runtime, MAICENTA did not start after installing. The
  installer and the portable ZIP now bring the needed files along.
- **Formatting in replies, forwards and drafts.** The quoted message keeps
  its fonts, colors, links, lists, line spacing and the images it carries,
  such as the logo of a signature, instead of turning into plain text, and
  drafts from the server open with their formatting. Tables and images from
  the web cannot be edited; a notice says so when a forward or draft
  contains them. Dark text colors are shown lighter in the dark editor.
- **Colors and numbered lists in sent mail.** Colors picked in the composer
  reach the recipient as chosen, and numbered lists count on instead of
  starting every line at 1.
- **No old reminders after setting up an account.** Appointments and tasks
  downloaded for the first time no longer announce reminders of the past
  days. Only appointments that have not started yet and task reminders still
  ahead come up.
- **Delete key only deletes from the message list.** On macOS, ⌫ moved the
  selected mail into the trash even after a click into its text, for
  example when one meant to correct a draft. ⌫ and Delete now act only
  while the message list has the keyboard focus, and the notice after
  moving mail to the trash, archive or junk offers "Rückgängig" to put it
  back.
- **Moved mail stays on screen.** After the server applied a move, the
  local copy was removed and only came back once the next synchronization
  downloaded it again from the new folder, so a mail dragged from the
  trash into the drafts disappeared for a while. MAICENTA now finds the
  message in its new folder (by its Message-ID on IMAP, by its unchanged ID
  on Microsoft Graph) and keeps the local copy with its text and
  attachments.
- **Server drafts can be edited.** Drafts whose text or attachments were
  not complete on this device opened read-only with "Entwurf nicht lokal
  bearbeitbar", which happened to every draft with an attachment, even a
  signature logo. Editing such a draft now downloads its text and every
  attachment first and then opens it in the composer with them. It stays
  read-only only offline or when a part cannot be downloaded, and the
  message then says which.
- **Search field height.** The frame of the search field in the title bar
  ended a few pixels above the scope button beside it. Both are now equally
  tall, and the frame still turns blue while the field has the focus.
- **Unread counts match the unread list.** Folder counters also counted
  drafts that carry no seen flag, which the list of unread mail leaves out, so
  "Ungelesene E-Mails" could show more mail than the view listed. Drafts are
  no longer counted, and the counters of an existing profile are recounted
  once on start.
- **Picking a folder ends the search.** A click on a folder or mailbox
  clears the search field and shows that folder's mail instead of keeping
  the search results.
- **Typing in the search field stays smooth.** The search waited a quarter
  second after each keystroke, but the list meanwhile filtered every mail's
  text on its own, so typing lagged with much mail. The search now runs once
  typing pauses for 0.4 seconds or at once on Enter, the current results
  stay until the new ones are in, and the text of the mails is left to the
  search index.
- **Selecting text scrolls along.** Selecting text with the mouse beyond
  the visible part of a mail did not scroll the reading pane or the message
  window: the view jumped back to the top and juddered. Dragging past the
  edge now scrolls on, as does turning the mouse wheel while selecting.
- **Folder names with umlauts read correctly.** IMAP servers such as WEB.DE
  send folder names with umlauts and other non-ASCII letters encoded, so
  "Entwürfe" appeared as "Entw&APw-rfe". The folder pane now shows the
  decoded names; existing folders are corrected with the next
  synchronization.
- **Attachments keep their names.** Names that the sender encoded, as
  Outlook does with long or non-ASCII names, were shown and forwarded
  undecoded for mail whose text was not downloaded, such as
  `=_utf-8_B_…pdf_=`, so a PDF no longer opened as a PDF. They are now
  decoded, and names stored that way are repaired when the profile opens.
- **Many attachments wrap onto further rows.** The compose window lists
  attachments in rows instead of one line that ran past the window's edge;
  very long names are shortened and shown whole in their tooltip.
- **A mail without text says so.** A mail that has only a subject was shown
  with "kein darstellbarer Text lokal gespeichert" and fetched again on every
  click on "Inhalt erneut laden", without a visible result. Once its complete
  content is in, the reading pane and the message window now say "Diese
  Nachricht enthält keinen Text." and no longer offer to reload it. The reload
  no longer reports missing external images when it was about missing text.
- **No more sign-in requests after a passing connection problem.** A sign-in
  that fails because the connection dropped, the mail server is busy or
  limits connections, or the OAuth server cannot be reached is now retried
  after one and three seconds and otherwise reported as a connection problem.
  Only a server that rejects the credentials again asks for a new sign-in,
  and in the background only when this repeats in the next synchronization.
  For password accounts the request now says that the server rejected the
  password instead of speaking of revoked access.
- **Without a connection, MAICENTA waits instead of complaining.** When none
  of the accounts' servers answers, for example in a new network, the status
  bar says so, everything stored stays usable and no sign-in is asked for.
  MAICENTA checks every 15 seconds and synchronizes by itself once a server
  answers. In public Wi-Fi with a sign-in page, synchronizing by hand
  explains that the browser is needed first.
- **Own domains get the right mail server.** Setting up an address on an own
  domain hosted at STRATO, IONOS, mailbox.org, Google Workspace, iCloud+,
  Fastmail, Zoho, Infomaniak, one.com, Hostinger, or GoDaddy now finds the
  host's servers, such as `imap.strato.de`, from the domain's MX record
  instead of guessing `imap.<domain>`. Other hosts are looked up in the
  Thunderbird provider database under the domain of their MX server.
- **Search finds the text of older Exchange mail.** For Microsoft 365
  accounts, only the newest mail had its text stored and the server was not
  searched, so an older mail was found by its subject and people only. The
  search now asks the server there as well, and the period for keeping mail
  offline applies to these accounts too.
- **Forwarded messages keep their attachments.** A forward now starts with the
  original's attachments, downloading those that are only on the server; one
  that cannot be loaded is named in a notice.
- **One mail no longer stops the synchronization of an account.** A mail
  whose sender has an empty name ended every pass with "display name must
  not be empty", so mail after it did not arrive.
- **Clearer report after synchronizing.** Mail whose content is not loaded
  completely, for example because of large images, is no longer listed; the
  reading pane offers to load the rest.
- **Profile export works in any folder on macOS.** Exporting failed with
  "Operation not permitted", because the sandboxed app may only write the file
  picked in the save dialog, not a temporary file next to it. The backup is
  now written straight into the picked file in that case.

## [0.1.0-beta.2] - 2026-12-14

Second public beta. Calendar, tasks, and contacts become full modules
with reminders, recurring appointments, CalDAV/CardDAV, and Microsoft
sync; mail gains rules, conversations, spaces, an advanced search, and
an English interface; Windows and Linux builds update themselves.

### Added

- Calendar, tasks, and contacts grew from prototype lists into full modules.
  The calendar has day, work-week, week, and month views with a time grid,
  a navigable mini calendar, and an appointment window with subject,
  location, all-day events, start and end, a reminder lead time, and a
  description; double-clicking a slot or day creates an appointment there.
  Tasks have a quick-entry line, lists for today, overdue, the next seven
  days, and completed tasks, a detail pane, and a task window with start
  and due dates, status, priority, a reminder with date and time, and
  notes. Contacts keep company, job title, several labelled e-mail
  addresses, phone numbers, and postal addresses, a birthday, a website,
  and notes, with a searchable list, a contact card, and "E-Mail senden"
  straight into the composer. All three can be edited and deleted.
- Reminders. Due reminders for appointments and tasks open a reminder
  window in the app that lists them with "Später" (postpone by 5 minutes to
  one day) and "Schließen"; closed reminders stay closed across restarts.
- Recurring appointments: daily, weekly (with weekdays), monthly, or yearly,
  every n days/weeks/months/years, ending never, on a date, or after a
  number of occurrences. Every occurrence shows in the calendar and has its
  own reminder; a single occurrence can be removed from a series, and the
  reminder window can close one occurrence at a time.
- System notifications for reminders. Due reminders also appear as
  notifications of the operating system, and upcoming reminders of the next
  14 days are handed to macOS and Windows ahead of time, so they still show
  after MAICENTA was closed. Linux shows them while the app runs.
- CalDAV/CardDAV accounts ("Kalender/Kontakte verbinden" in the account
  settings). MAICENTA finds the calendars, task lists, and address books of
  the account, shows them with their colors in the calendar, task, and
  contact panes, and synchronizes them in both directions: local changes and
  deletions go to the server, server changes and deletions come back, with
  entity tags guarding against lost updates. Events, tasks, and contacts
  can be stored in any synchronized collection; each collection can be
  switched off. Tested against Radicale; works with Nextcloud, iCloud,
  Posteo, mailbox.org, Synology, and other standards-based servers.
- Profile schema 18 carries existing appointments, tasks, and contacts over;
  a contact's single e-mail address becomes the first entry of its list.
- In-app updates. MAICENTA looks for a new release at startup and then once
  a day, shows its release notes, and on Windows and Linux downloads,
  verifies, and installs it with one click and a restart (Velopack). On
  macOS the dialog downloads the new DMG; the sandboxed app cannot replace
  itself yet. Options → "Automatisch nach Updates suchen" turns the check
  off; it also pauses while offline mode is switched on by hand.
- Automatic profile backup before every schema migration. Before a new
  version changes the profile, MAICENTA writes an encrypted snapshot next to
  it (`maicenta.sqlite.schema-<old>.bak`) and keeps the two newest; if the
  snapshot cannot be written, the profile is not migrated. The README
  explains how to restore it.
- Advanced search: the button next to the search field opens a form for
  words, sender, recipient, subject, text, a time range and "only mail
  with attachments". It writes filters into the search field, which can
  also be typed directly, in German or English: `von:`/`from:` (a name,
  an address, or `@domain`), `an:`/`to:`, `betreff:`/`subject:`,
  `text:`/`body:`, `anhang:ja`/`has:attachment`, `ab:`/`since:` and
  `bis:`/`until:` with a date such as `01.03.2025` or `2025-03-01`.
- "All Inboxes" in Favorites lists the inbox mail of every account the
  active space shows in one view, with their unread count as its badge.
- Mail rules, like a desktop mail client's rules wizard. Start → Rules, or
  "Create rule…" on a mail, opens the rules. A rule watches one account or
  all of them.
  - Conditions, which must all match: text in the sender, recipients,
    subject, message text, or subject or message text. Each compares as
    "contains", "contains the word" or "is exactly", and several values
    count as alternatives. Further conditions: has an attachment, sent to
    me, sent only to me, larger than a size.
  - Exceptions use the same building blocks; if any of them matches, the
    rule is skipped.
  - Actions: move to a folder, delete into the trash, forward to addresses
    (with the attachments stored locally), mark as read, flag for
    follow-up. "Stop processing more rules" ends the chain for a mail.
  - When rules run: on new inbox mail received after a rule was created,
    right after each synchronization, and each mail only once. Moves are
    handed to the server in the same synchronization. "Save and run now…"
    runs a rule over every mail of a chosen folder, after showing how many
    mails it matches.
  - A rule never forwards mail sent from the account itself, so forwarding
    to your own address cannot loop.
  - Rules are kept in the encrypted profile and are removed together with
    their account.
- Sent mail lands in the server's "Sent" folder. On IMAP accounts whose
  server does not file SMTP submissions itself (all but Gmail and
  Microsoft), MAICENTA appends a read copy there with IMAP `APPEND`, also
  for mail forwarded by a rule. Every message now goes out with its own
  Message-ID; once the server's copy arrives in the next sync, it replaces
  the copy kept on this device, so the message is never listed twice. If
  the copy cannot be filed, the message is still sent and a notice says so.
- A small blue arrow marks mail you replied to or forwarded, in the message
  list and in conversations. The mark reaches the server (`\Answered` and
  `$Forwarded` on IMAP; on Microsoft accounts the reply or forward icon
  Outlook shows), and marks set by other mail clients are shown too.
- Conversations: the reading pane offers "Conversation (n)" when a mail has
  earlier or later messages across folders and accounts in the active space,
  including your own replies in "Sent". "All" includes every account. Each
  message opens in its own window. Replies now carry
  `In-Reply-To` and `References`, so other mail clients thread them as well.
  The headers of mail cached before this version are fetched in the
  background, at most a few hundred per folder and sync.
- The folder pane and the message list can be resized by dragging the
  divider next to them; the reading pane takes the rest. The divider turns
  blue on hover, a double click restores the default widths, and each pane
  keeps a sensible minimum and maximum so the reading pane never gets too
  narrow. The widths are kept in the profile across restarts.
- Mails in the trash can be deleted for good: the red trash button on the
  row, Delete in the context menu, the ribbon, or the Delete key ask for a
  confirmation and remove the mail. On a server account the next sync
  deletes it there too, in the last known server folder. Single-message IMAP
  deletion requires UID-scoped expunge. On servers
  without it, the removal remains local and the app shows a warning while
  normal synchronization continues. This also works from the list of an
  account's largest mails.
- Folders have a context menu on right-click: mark all as read, create a new
  folder, and rename or delete your own local folders. Trash and Junk also
  offer "Empty folder", which deletes their mails permanently after a
  confirmation. On a server account the next sync deletes them there too
  (IMAP: flag as deleted and expunge; Microsoft Graph: permanent delete),
  with a recorded scope. Microsoft Graph deletes only the messages already
  cached in that folder at confirmation and still in it at sync time.
  Messages with pending changes stay. Timestamp-only Graph purge jobs
  created by earlier development builds are discarded on profile upgrade.
- The reading pane names the recipients of a mail instead of a bare "to me":
  the account's own address appears as "me (address)", followed by the other
  recipients. A click on the line shows From, To, Cc, and Bcc in full, ready
  to copy.
- Find the mails that take up the most space. The message list can be sorted
  by size (largest first) from the sort menu in its header, and the "…" menu
  of an account shows the largest mails of all its folders. Each row then
  shows the mail's size on the server; mails of 10 MB or more are
  highlighted. Sizes come from the server (`RFC822.SIZE` for IMAP, the
  message size property for Microsoft Graph); mails synchronized earlier get
  theirs during the next syncs.
- Microsoft accounts connected through Microsoft Graph bring their
  calendars, contact folders, and Microsoft To Do lists along, without a
  server address. They synchronize in both directions with every sync and
  belong to the account, so spaces, the calendar toggles, and profile export
  include them. Accounts added earlier show a button in the calendar, task,
  and contact panes to sign in once more and grant the access.
- Spaces (German "Bereiche") such as Work, Apartments, or Private. A space
  groups whole accounts: when it is active, the folders, mails, calendars,
  tasks, and contacts of every other account are hidden. The switcher next
  to the module name in the title bar changes the space or goes back to
  "All"; "Manage spaces" creates, renames, colors, and deletes them. Spaces
  are part of the profile, so profile export and import carry them along.
- A Dark Mode / Light Mode button in the View tab of the ribbon switches the
  app's appearance with one click.
- A trash button on every mail in the list moves it to the trash with one
  click.
- An English user interface. File → Options → Language switches between
  the system language, German, and English without a restart; "System
  language" shows German on German systems and English everywhere else.
  Dates follow the language (`27/07/2026` and `Monday, 27 July 2026` in
  English), and so do synchronization warnings from the core and the
  welcome message of a new profile.
- Keyboard shortcuts for the main window: new item, reply, reply all,
  forward, delete, follow up, and sync. macOS uses the Apple Mail keys
  (⌘N, ⌘R, ⇧⌘R, ⇧⌘F, ⌫, ⇧⌘L, ⇧⌘N); Windows and Linux use the Outlook keys
  (Ctrl+N, Ctrl+R, Ctrl+Shift+R, Ctrl+F, Del, Insert, F9). The ribbon
  tooltips name them. Delete and Backspace keep editing the search field
  while it has the focus.
- Images can be placed in the text of a new message: pasted from the
  clipboard or chosen with "Bild" on the "Einfügen" tab. PNG, JPEG, and GIF
  images of up to 10 MiB, at most 20 in a message, travel inside the
  message and count toward the 18 MiB limit of its attachments. Drafts
  keep them, and the local copy of a sent message shows them.
- A choice next to the search field sets where mail is searched: the
  current folder, the current folder with its subfolders, the current
  mailbox with all folders of its account, or all mailboxes. All Inboxes
  searches the inboxes it shows; a search follows when another folder is
  selected.

### Changed

- Windows releases ship as an installer (`…-windows-x64-Setup.exe`) and a
  portable ZIP, Linux releases as an AppImage. Both update themselves.
  Copies unpacked from the 0.1.0-beta.1 ZIP or tarball must be replaced once
  by hand; profiles are kept.
- The options dialog scrolls when the window is too low for all entries.
- Search ranks results by a relevance score that also counts how recent
  a mail is: among similar matches the newer mail comes first, a match in
  the sender or subject beats one in the text only, and the exact sender
  or subject beats a newer mail that matches less well. While searching,
  the sort menu offers "Relevance" (the default) and "Date received",
  which lists the newest matches first.
- Web addresses in the description of an event and the notes of a task
  show as blue links and open in the browser with a click, such as the
  Teams link of a meeting invitation, also in Outlook's `Text<https://…>`
  form. A click beside a link or on the pencil edits the text.
- Web addresses written as text in a mail, such as in plain-text mails,
  are links as well: a click opens them, and a right-click copies them.
- A click on an attachment opens it in the system's default app, such as
  Preview for PDFs and pictures; one still on the server is fetched first,
  with a spinner on its card. The arrow next to the card offers "Open" and
  "Save As …". Files that could run programs (`.app`, `.command`, `.pkg`,
  `.exe` and the like) are not opened, only saved. Opened copies are kept
  in the app's temporary folder and removed at the next start.
- Links in a mail open on click: web and phone links in the system's
  browser or app, `mailto:` links in a new mail. Other kinds of links stay
  blocked with a notice. Hovering a link shows where it leads at the bottom
  left, like a browser, and a right-click offers "Open Link" and "Copy
  Link" ("Copy Email Address" for `mailto:`).
- Attachments are shown right under the header of a mail, in the reading
  pane and in the message window, instead of below its text. Each card shows
  a file-type icon and highlights on hover.
- Lists that mix folders, such as All Inboxes, Unread Mail, follow-up and
  search results, name each mail's account and folder next to its date.
- Mails older than yesterday show their full date including the year
  (07.12.2023) in the message list and the reading pane, since a folder can
  span many years.
- The account dialog has a separate field for your name, which recipients
  see as the sender. Until now the account name, a label such as "Gmail" or
  "Work", went out as the sender name. The account name is now only shown in
  MAICENTA. Existing accounts send the bare address until a name is entered
  under Account Settings.
- The first synchronization of a new IMAP account fetches the folder list
  and the inbox first, so the newest mail appears within seconds; the other
  folders follow right after. Until then the message list says that mail is
  loading instead of "No messages found".
- The trash button on each mail is red. On hover it fills, grows a little,
  gets a soft red background, and gives a short wiggle, unless the system
  is set to reduce motion.
- The sync buttons in the title bar and the Send / Receive tab turn while a
  sync is running, and their tooltip says so. Before, a click only answered
  "Sync is already running".
- The For Follow Up favorite shows how many flagged mails there are, like
  Unread Mail shows its count.
- After a mail is deleted, moved, or flagged, the selection stays in place:
  the next mail below is selected instead of jumping back to the top.
- The interface moves: ribbon buttons light up and lift on hover; mail rows
  show a hover color; a deleted or archived mail slides out of the list;
  folder groups fold open and closed with a turning arrow; dialogs fade
  and grow into place; and notices float as rounded cards with an icon for
  success, warning, or information. Tooltips are rounded and appear a
  little faster. All motion is skipped when the system is set to reduce
  motion.

### Fixed

- Google's mails, such as replies to a review, squeezed their text into a
  narrow strip that broke words after a few letters. Spacer cells like
  `<td width="22">&nbsp;</td>` now keep their width instead of taking
  a share of the whole row.
- "Unread" and "Flagged" list older mail as well. The app loads the
  newest 100 mails of each folder, so the views showed only a few of the
  unread mails their badge counted. Up to 1000 older unread or flagged
  mails per folder now load with them; the full folder list still shows
  them only once older mail is loaded up to them.
- Mails whose content cell is styled `display:block`, such as the alerts
  of Prometheus Alertmanager, showed an empty body. Table cells now stay
  cells unless they are hidden.
- "Unread Mail" and "For Follow Up" list the newest mail first across
  accounts instead of one account after the other.
- Newsletters with deeply nested layout tables no longer freeze the app.
  Each level of nesting about doubled the layout work, so twenty levels
  took minutes. Nested tables now keep their cell's width as their limit,
  and single-column tables nested six levels deep or deeper, the wrappers
  newsletters use for spacing and backgrounds, are shown as blocks. Tables
  with several columns stay tables, so their cells keep sharing the row
  without running over the edge.
- Text in mails built from deeply nested tables, as many newsletters are,
  can be selected with the mouse again. Only the outermost table scrolls
  sideways now; each nested scroll view was a selection area of its own.
- Messages sent through a Microsoft account reach their Bcc recipients.
- A mail the parser fails on, such as one with a malformed
  quoted-printable part, is listed as unreadable instead of stopping the
  sync of its account.
- A mail opened in "Unread Mail" or under the Unread filter no longer
  vanishes from the list the moment it is marked read; it stays, shown as
  read, until another mail or folder is chosen.
- "Unread Mail" leaves out deleted mail and junk, in the list and in its
  badge. Gmail's All Mail, Starred and Important no longer count their
  copies of mail from other folders a second time: IMAP folders marked as
  such views (`\All`, `\Flagged`, `\Important`) get their own role.
- A synchronization no longer sends "Unread Mail", "For Follow Up" or "All
  Inboxes" back to a single inbox.
- Synchronizing large mailboxes took many minutes. Every flag change the
  server reported, and every newly fetched mail, recounted all folders of
  all accounts. A full flag pass over tens of thousands of mails did this
  once per mail. Now only the folders a change affects are recounted, and
  flags that did not change are not written at all.
- Replying to or forwarding a mail quoted only the shortened preview from
  the message list, ending in "…", and would have sent it that way. The
  quote now holds the mail's full text: its plain-text part, or the
  readable text of its HTML with paragraphs and line breaks kept.
- Very short appointments in the day and week view overflowed their block
  (striped bar with "bottom overflowed"). Their title now fits the block
  and is cut off at its edge when the text is taller.
- Newsletters built with Unlayer, whose columns set a minimum width above
  their maximum width, were squeezed into a narrow strip. As in a browser,
  the minimum width now wins.
- Mails that place their text between narrow spacer cells, such as IONOS
  invoices, use the full width again instead of wrapping after every word.
- Reply All in the ribbon answered only the sender; it now answers all
  recipients, like Reply All in the reading pane.
- An appointment could not be opened by clicking where the red
  current-time line crosses it in the calendar.
- When a mail server rejects an account's sign-in, for example because its
  access was revoked in the Google or Microsoft account, MAICENTA first
  fetches a fresh access token and tries once more. If that fails too, it
  explains that access was revoked or has expired and offers to sign in
  again, instead of showing the server's raw `AUTHENTICATIONFAILED` error.
- Opening a mail whose cached copy holds no readable text loads its content
  from the server right away, instead of showing "No displayable text is
  stored locally" until "Reload content" is clicked. Each mail is fetched at
  most once per session, and not in offline mode.
- HTML mails that center their content in a width-limited table, such as
  Google's account security alerts and many newsletters, no longer show
  their text as a narrow column of single letters. Such tables now take the
  available width up to the maximum the mail asks for.
- In dark mode, mails that bring their own text or background colors are
  shown on a light background, so dark text stays readable. A sun and moon
  button next to the safe-view notice switches a single mail between a light
  and a dark background.
- Removing an account no longer blocks the app. The account, its folders,
  and its messages disappear at once and are deleted in the background. A
  running synchronization stops before the next account or IMAP folder
  instead of finishing the whole pass over every account plus calendars and
  contacts.
- Deleting or caching many messages no longer slows down with the size of
  the profile. Every saved or deleted message used to scan the whole search
  index; profile schema 20 looks index entries up by key, which makes
  removing a large account many times faster. As before every schema change,
  MAICENTA keeps a copy of the profile from before the update.
- The account dialog recommended Microsoft 365 for Gmail addresses because
  Microsoft's tenant lookup also answers for `gmail.com`. Gmail domains and
  mail servers at Google now take precedence.
- A browser sign-in that was abandoned, for example by closing the browser
  window, no longer leaves the account dialog stuck. While MAICENTA waits for
  the browser, "Cancel sign-in", "Back", and "Cancel" stay available, and the
  sign-in can be started again.
- Opening a profile that a newer MAICENTA version has already migrated
  now explains what happened instead of showing a raw storage error: the
  startup screen says the data is unchanged and links to the current
  version, and importing a backup from a newer version says the same.
- The macOS installation notes in the DMG and on the release page describe
  the approval under System Settings → Privacy & Security. Since macOS 15
  the right-click → Open shortcut they named no longer offers an Open button.
  The DMG now also contains "Getting Started.txt" in English, and the release
  page repeats the installation notes in English.
- DAV upload conflicts now preserve the complete local event, task, or contact
  as an editable local conflict copy before accepting the server version.
  Conflict notices survive subsequent network failures and restarts; retries
  do not duplicate recovery copies. Profile schema 19 records their provenance
  atomically with the copy and the source's sync state.
- A mail whose attachment names hold umlauts the sender did not encode,
  common in older mail, no longer stops the synchronization of its whole
  account with an unreadable server response. Such an error is now shown
  as a short reason instead of the raw bytes of the response.

### Known limitations

- **Unsigned builds.** macOS reports "“MAICENTA” Not Opened"; since macOS 15
  the app has to be allowed once under System Settings → Privacy & Security
  → Open Anyway, and again after each new DMG. Windows SmartScreen warns on
  first start. The downloads describe both. Signing and notarization follow
  with the Apple Developer and code-signing certificates.
- **macOS installs updates by hand.** The sandboxed app reports new versions
  and downloads the DMG but cannot replace itself yet.
- **First self-updating release on Windows and Linux.** Copies installed with
  this release's Setup.exe or AppImage update themselves from the next
  release on; the update path has not yet run on users' machines.
- **Linux shows reminder notifications only while MAICENTA runs.**
- **CalDAV/CardDAV** is tested against Radicale only so far.
- **Google sign-in in the browser is not offered.** Google approves the
  Gmail permission it needs only after a paid security assessment that
  has to be renewed every year. Gmail and Google Workspace accounts
  connect with an app password; the account dialog explains the steps
  and opens Google's page for creating one. Builds of your own can
  carry a Google client secret and offer the browser sign-in.
- **Microsoft consent screen** shows "unverified publisher" until the Entra
  publisher verification is complete. Tenants that block unverified apps
  need a one-time admin consent.
- **On-premises Exchange (EWS)** is detected but not supported.
- **Server folders** cannot be created, renamed, or deleted from MAICENTA
  yet; local folders can. Trash and Junk can be emptied on the server.
- **Retry and backoff** after mail synchronization errors are basic; a
  failed pass is reported and retried on the next interval.
- **Pasting images on Windows** from the clipboard is not possible yet;
  "Bild" on the "Einfügen" tab inserts an image from a file instead. Drafts
  filed on the server hold their images in the text, which not every mail
  program shows.

## [0.1.0-beta.1] - 2026-11-03

First public beta of the desktop client for macOS, Windows, and Linux.

### Added

- Local-first desktop mail client with an Outlook Classic-inspired layout:
  Favorites, account folder trees, message list, reading pane, composer, and
  a dedicated message window.
- IMAP/SMTP accounts with password or app password, and Microsoft 365 /
  Google sign-in through the browser (OAuth 2.0 with PKCE, refresh tokens in
  the encrypted profile).
- Microsoft Graph connector for Exchange Online tenants where IMAP/SMTP AUTH
  is disabled: folder discovery, per-folder delta synchronization, bounded
  HTML bodies with inline images, on-demand attachments, read/flag/move,
  server drafts, and sending.
- E-mail-first account setup: enter the address, MAICENTA detects Microsoft
  365, Google, or IMAP/SMTP settings and recommends a method; every
  alternative stays one click away.
- Encrypted SQLCipher profile with a random master key in the operating
  system credential store, authenticated attachment objects, and
  password-protected profile export and import.
- Bounded incremental synchronization: UIDNEXT/CONDSTORE/QRESYNC for IMAP,
  IMAP IDLE for the visible folder, delta cursors for Graph, silent
  background passes with progress in the status bar.
- Safe HTML rendering: HTML5 sanitizer, remote images blocked by default,
  inline `cid:` images resolved from memory.
- Rich-text composer with attachments, drafts with an encrypted offline
  queue, reply, reply all, forward, importance.
- Sending from provider aliases ("send as"): each account keeps a list of
  additional sender addresses, the composer offers them in the "Von" field,
  replies default to the alias the original message was addressed to, and
  drafts remember their sender.
- Profile-wide weighted search over subjects, senders, recipients, and, on
  request, cached bodies and attachment names.
- Local calendar, tasks, and contacts persisted in the profile.
- Collapsible folder tree with persisted state for nested folders, the
  Favorites section, and each account.
- "Über MAICENTA" with version, platform, a copyable diagnostics line for
  bug reports, and open-source licenses of the Flutter and Rust
  dependencies.
- German and English localization of the folder shell.
- New profiles start with empty local folders and a single welcome message
  that walks through adding an account, folders and Favorites, search,
  modules, profile backup, and reporting bugs.

### Known limitations

- **Unsigned builds.** macOS shows "cannot be opened" until the app is
  started once via right-click → Open; Windows SmartScreen warns on first
  start. Both are documented in the downloads. Signing and notarization
  follow with the Apple Developer and code-signing certificates.
- **Google sign-in in the browser is not yet available** because the
  Google OAuth client is still under verification. Gmail and Google
  Workspace accounts work through IMAP with an app password; the account
  dialog recommends that path automatically.
- **Microsoft consent screen** shows "unverified publisher" until the Entra
  publisher verification is complete. Tenants that block unverified apps
  need a one-time admin consent.
- **On-premises Exchange (EWS)** is detected but not supported.
- **Permanent deletion** of messages has no dedicated workflow yet;
  messages moved to the trash stay there until the server or another client
  removes them.
- **Server folders** cannot be created, renamed, or deleted from MAICENTA
  yet; local folders in the local profile can.
- **Retry and backoff** after synchronization errors are basic; a failed pass
  is reported and retried on the next interval.
- **Windows and Linux** builds are produced by the release workflow but have
  had less manual testing than macOS.
- Profiles are migrated in place between versions. Keep a password-protected
  export before upgrading a beta anyway.

[Unreleased]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.6...HEAD
[0.1.0-beta.6]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.5...v0.1.0-beta.6
[0.1.0-beta.5]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.4...v0.1.0-beta.5
[0.1.0-beta.4]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.3...v0.1.0-beta.4
[0.1.0-beta.3]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.2...v0.1.0-beta.3
[0.1.0-beta.2]: https://github.com/Tim0theus/maicenta/compare/v0.1.0-beta.1...v0.1.0-beta.2
[0.1.0-beta.1]: https://github.com/Tim0theus/maicenta/releases/tag/v0.1.0-beta.1
