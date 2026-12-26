# Changelog

All notable changes to the LaunchKeeper app are documented here. The format
follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/). The engine
underneath is [launchkeeper](https://github.com/tietjen/launchkeeper)
(`LaunchKeeperKit`); its changes are listed there.

## [1.13.0] — 2026-12-26

Needs LaunchKeeperKit 0.21.0 (unchanged). Helper (0.3.0) and service
(0.2.0) are unchanged.

### Changed
- **Quarantine: the actions are where the rows are.** **Tick all**, **Delete
  Due Entries…** and **Remove empty entries** moved from the window's toolbar
  to an action bar right above the list; the toolbar keeps **Reload**. With
  checkboxes set, the bar shows “N selected” with **Restore (n)**, **Delete
  for Good (n)** and **Clear selection** — n is how many of the ticked
  entries the action fits. Both only add to the queue, as the panel in the
  right column does.

### Added
- **Right click on a quarantine row.** Tick or untick, restore or delete for
  good (into the queue), take the entry out of the queue, show it in Finder,
  tick all. On a ticked row the actions stand for all ticked entries, on any
  other row for that entry alone.

### Fixed
- **Queue: no switching between restore and delete for a quarantine entry.**
  The action picker in the queue offered **Restore from quarantine** for
  every queued quarantine entry — also for one that only goes back in
  Terminal or by a swap. The run refused those, but the choice should not
  have been there. Take the entry out and add it again to change the action.
- The detail column no longer says an entry from outside your home folder
  has no checkbox (it has one since 1.12.1, for deleting).

## [1.12.1] — 2026-12-26

Needs LaunchKeeperKit 0.21.0 (unchanged). Helper (0.3.0) and service
(0.2.0) are unchanged.

### Changed
- **Quarantine: every entry that holds files can be ticked.** Entries of
  your quarantine that came from outside your home folder (an app from
  `/Applications`, an update's old version) had no checkbox, because the app
  cannot restore them — but it can delete them. **Tick all** now covers them;
  **Delete for good** takes them, **Restore from quarantine** leaves them
  out and the panel says why.

## [1.12.0] — 2026-12-24

Needs LaunchKeeperKit 0.21.0 (unchanged). Helper (0.3.0) and service
(0.2.0) are unchanged.

### Added
- **System extensions: remove with the app.** A system extension (driver,
  network filter, VPN) whose app is installed now offers "Mit App
  entfernen": after a question, LaunchKeeper asks the Finder to move the
  app to the Trash; macOS asks for the administrator password and removes
  the extension with it. LaunchKeeper then reads the list of extensions
  again and reports what really happened — removed, marked for removal at
  the next restart, or still present. Tried on a real driver extension
  (macOS 27.3).
- Next steps "App öffnen" (many apps can remove their extension
  themselves) and "App im Finder zeigen" at such entries.
- Manual chapter 5 "Systemerweiterung mit ihrer App entfernen".

### Safety
- Only on a click and after a question; one removal at a time. The app is
  checked again right before: it must still carry exactly this extension,
  and it is never LaunchKeeper itself. Nothing is deleted — the app lies
  in the Trash.
- New: the app may send Apple events (entitlement
  `com.apple.security.automation.apple-events`), used only to ask the
  Finder for this one step. macOS asks once whether LaunchKeeper may
  control the Finder.
- Refused before the Finder is asked: an app inside another app, in a
  Trash, on another volume or behind a link. The question names the app's
  full path and every extension it carries — macOS removes all of them.
- If the Finder does not answer in time (macOS may still be waiting for
  the password), the result is reported as open, not as "nothing changed".

## [1.11.0] — 2026-12-24

Needs LaunchKeeperKit 0.21.0. Helper (0.3.0) and service (0.2.0) are
unchanged.

### Added
- **Apps: update an app.** Where an update can be verified, the "Update"
  section offers "Aktualisieren…" — for Sparkle apps with a passed
  pre-check and for Homebrew casks; never for App Store apps. The dialog
  explains first, then offers "Nur prüfen" (download, every check,
  discard) and "Aktualisieren". The app is replaced only if every check
  holds: the download carries the signature of the key in the installed
  app, it is the same app from the same maker in a newer version, and it
  is notarized. Each check is shown on its own line.
- **Quarantine: bring the old version back.** The replaced version is
  kept as an entry of the kind "App aktualisiert (alte Version)";
  "Alte Version zurückholen…" swaps the two versions again — the plan
  first, then the swap.
- Help and manual (chapter 3 "Aktualisieren", chapter 9 "Was den Mac
  verlässt").

### Safety
- Nothing runs before the click in the dialog; one run at a time, not
  while the queue runs; the dialog cannot be closed during a run; Return
  starts neither the update nor the swap.
- Right before a run the app is read again from disk; another app at
  that place is refused before anything is downloaded.
- Everything the kit, a feed or Homebrew says is shown as plain text.

### Fixed
- The help's answer to "Sendet LaunchKeeper Daten ins Internet?" named
  only LaunchKeeper's own update check; it now names the checks and
  downloads for other apps as well.

### Known limits
- Quitting LaunchKeeper during a run is not prevented, and a running
  download cannot be cancelled.
- The new dialogs were built and unit-tested, not looked at on screen
  before the release.

## [1.10.0] — 2026-12-23

Needs LaunchKeeperKit 0.20.2. Helper (0.3.0) and service (0.2.0) are
unchanged.

### Added
- **Apps: which apps have a newer version.** "Nach Updates suchen" in the
  toolbar of the Apps view asks each app's update source — the vendor's
  Sparkle feed, the Mac App Store, Homebrew — whether a newer version
  exists. A row with a newer version carries "Update"; "Nur Apps mit
  Update" filters; a line above the list sums up the check.
- **The pre-check.** The detail's new "Update" section shows installed →
  offered version, the source, how to install the update (in the app, in
  the App Store, or the Homebrew command to copy), the date and a link to
  the release notes — and whether the update could be verified before it
  replaces the app (HTTPS, an update key in the installed app, a signature
  or checksum for the download), with the reasons when it could not.
- **Overview:** a tile "Updates" under "Zu tun" — only after a check the
  user started, and only when it found something.
- Help and manual (chapter 3 "Updates anderer Apps", chapter 9 "Was den
  Mac verlässt").

### Safety
- **Asked only on a click.** The check tells every vendor that its app is
  installed here, so it never runs by itself. The first click shows how
  many apps and lists every address that would be asked. Where an app's updates
  come from, and who would be asked, is read locally and shown before
  any request.
- **Display only.** Nothing is downloaded, nothing is replaced.
- An answer counts only while the app's local facts are the ones that
  were asked about (path, identifier, version, build, feed, cask
  version): after an update or a replaced bundle the old notice does not
  stick. What is asked is exactly what the explanation showed.
- A release-notes link is opened only for HTTPS and a plain public host
  name; the host is shown as text, never as markup.
- Links from a feed are opened only when they are HTTPS; the store link
  only when it is the App Store's own scheme and host.

## [1.9.0] — 2026-12-18

Needs LaunchKeeperKit 0.19.0. The helper stays at 0.3.0; the service
(`LaunchKeeperAgent`) is 0.2.0 — the app restarts a running 0.1.0 at launch.

### Added
- **The watch while LaunchKeeper is closed.** Settings › Watch while the
  app is closed › **Also watch while LaunchKeeper is closed** lets the
  per-user service (the one that keeps the app ledger) look for new and
  changed autostart entries: whenever an autostart location is written,
  every 30 minutes, and at every login — what was installed while you were
  logged out is noticed, too. It reports as a notification from
  LaunchKeeper; a click opens the entry. Off by default; needs the service
  (Settings › App ledger).
- While LaunchKeeper's own watch runs, the service leaves the reporting to
  it. What LaunchKeeper changed itself is listed, not notified — also by
  the service.
- The watch view lists what the service noted while the app was closed
  (taken in when the app comes to the front) and says who watches once the
  app is closed.

### Fixed
- **A queue with many app leftovers seemed to hang** ("Plan wird für alle
  Einträge berechnet …", then a run that did not move): for every item the
  engine measured the leftovers of every app, twice. With kit 0.19.0 an
  item looks at its own app only.

### Safety
- The service's watch never reads macOS's Background Task Management — it
  would make macOS ask for Touch ID out of nowhere — checks no signatures
  and opens nothing in your folders. It therefore sees a little less than
  the app's own watch.
- It takes exactly one thing from outside: two switches the app writes
  into `~/Library/Application Support/launchkeeper/watch/settings.json`.
  It never asks for the notification permission itself; it uses the one
  you gave LaunchKeeper.

## [1.8.0] — 2026-12-18

Needs LaunchKeeperKit 0.18.0. The helper stays at 0.3.0; new: the ledger
agent 0.1.0.

### Added
- **The app ledger in the background.** Settings › App ledger › **Keep the
  ledger in the background** turns on a small per-user service
  (`LaunchKeeperAgent`, registered with macOS as a login item of
  LaunchKeeper). It starts at login, runs while LaunchKeeper is closed, and
  remembers for each app what belongs to it and since when: one update at
  the start, one whenever a name appears or disappears in a folder where
  apps keep their things, one every six hours. Off by default.
- **Apps** shows what the ledger adds: **In the ledger since**, a note on
  every line (**Already there when the app came on record**, **Since the
  app was new**, **Came later — first seen …**), and a new section
  **Deleted, with leftovers** — apps whose bundle is gone but that left
  something on disk, with what still existed at the last update.
- Overview › State: the tile **App ledger** (off, running with the time of
  the last update, waiting for approval, older version, not reporting).
- After an update of the app the service restarts: it quits by itself
  once its binary was replaced and macOS starts the new one; the app also
  restarts it at launch when it still runs the older version, and
  **Restart service** does it by hand. A restart that cannot turn the
  service on again shows as a problem on the overview, not as "off".
- Settings › App ledger shows whether the service has Full Disk Access.

### Safety
- The service runs as the user, exits when started as root, and has no
  interface: no XPC, no network, no arguments, no configuration. The app
  turns it on and off through macOS and reads the files it writes.
- It reads the application folders and the Library by name, never the
  user's own folders, and other apps' containers only with Full Disk
  Access. It writes only `~/Library/Application Support/launchkeeper/ledger`
  (0700/0600) and changes nothing about the apps.
- "Running" means the service's process exists (same process id, started
  no later than its status says) — not that a status file is young.

## [1.7.0] — 2026-12-17

Needs LaunchKeeperKit 0.17.2. The helper stays at 0.3.0.

### Added
- **Apps.** A new view under Views: every app from `/Applications` and
  `~/Applications`, what starts on its behalf, and what on disk belongs to
  it. The list shows name, bundle ID and the number of inventory entries
  tied to the app; search by name, bundle ID, team or path; **Only apps
  that start something**. Below the apps: entries whose bundle lies outside
  the application folders or is gone, and entries no rule ties to an app.
  The detail column lists **Starts automatically** (with the reason and how
  sure the tie is, and the way to the entry in the inventory) and **Belongs
  to the app** — the app's ledger in the levels Certain, Likely and
  Unclear, each line with its kind and the rule behind it, and notes for
  lines that probably hold your data, carry a caveat or lie in a system
  folder. Your own folders (Documents, Desktop, Downloads, Pictures, Music,
  Movies, iCloud Drive …) never appear. The view only explains; it removes
  nothing. Containers are looked into only with Full Disk Access.

## [1.6.0] — 2026-12-16

Needs LaunchKeeperKit 0.16.0. The helper stays at 0.3.0.

### Added
- **Overview.** A start page at the top of the sidebar. **To do** shows a
  tile only when something is behind it: an incomplete inventory, entries
  that are new since the last look, orphaned entries, queue items with a
  problem (failed or refused), open queue items (including those to be done
  by hand), due quarantine entries with their size and the threshold, app
  leftovers, and a helper that waits for approval or still runs an old
  version. A click on a tile opens the list behind the number. With nothing
  to show it says **Nothing to do**. **State** is always there: inventory
  (entries, last read), quarantine (entries, size), watch (on or off,
  noticed foreign changes), helper and Full Disk Access. The right column
  lists the new entries by name; a click shows the entry in the inventory.
- **New since last look.** LaunchKeeper remembers which startup entries you
  have already seen. Whatever appears later counts as new until you choose
  **Mark as seen** — in the toolbar of the overview and of the list, and in
  the right column. That changes nothing about the entries. The sidebar row
  under Inventory appears only while something is new. The first scan after
  the update only sets the starting point. It works with the watch off, and
  entries LaunchKeeper restores itself count too. New entries that **Hide
  Apple** currently hides stay new; network listeners are not reported
  again each time their program restarts; after an incomplete scan the
  entries of the source that did not answer are not reported as new later.
  The seen entries are kept in
  `~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/seen.json`
  — entry keys only, created readable for the user only (0600, folder
  0700), never sent anywhere.
- **Tick all (N)**, ⇧⌘A, in the toolbar of every view with tick boxes
  (inventory lists, Background, Packages, App leftovers, Quarantine): ticks
  every row the view shows right now that can be ticked and is not in the
  queue yet — a filter or the search narrows it. In App leftovers it ticks
  only apps that are really gone, even when present and unclear ones are
  shown. Nothing runs; the right column offers the fitting actions as
  before.
- **Deleting quarantine entries for good as a batch.** With ticked
  quarantine entries the right column offers **Delete for good** next to
  **Restore from quarantine**. Entries only the Terminal can delete are
  left out, and only entries that still have a tick box count. Entries of
  the system's quarantine go through the helper with the run's single
  Touch ID prompt. This complements **Delete Due Entries…**, which deletes
  only due entries directly.
- **The queue confirms what cannot be undone.** Before a run that contains
  **Delete for good** items it asks once more and names the quarantine
  entries that will be deleted (up to eight, then “and N more”), so Return
  on **Run all** never deletes unasked. Exactly the confirmed items are
  deleted: one that was not confirmed for this run is refused (“not
  confirmed — deleting for good only runs after your confirmation”). An
  item that was refused or failed earlier, and a queue reloaded after a
  restart, are asked about again.

### Changed
- The window opens on the overview instead of “Alle Einträge” (All
  entries).
- The app leftovers check still runs only when the view is opened. Until
  then the overview shows a tile **App leftovers** with “?” under
  **State**; a click opens the view and starts the check (about half a
  minute).

## [1.5.0] — 2026-12-16

Needs LaunchKeeperKit 0.16.0. The helper is now 0.3.0: after the update the
app asks once to restart it (Settings › Helper), as after every helper change.

### Added
- **Size in the quarantine.** Every entry shows what it takes up on disk,
  the view shows the total, and the detail column has **Size** and the
  entry's age. “at least” marks a lower bound: part of an entry could not
  be read. Sizes are measured in the background.
- **Due entries.** Entries that are older than a threshold and still hold
  files are listed first, under **Due — older than N days**, with their
  combined size. It is a suggestion only: LaunchKeeper deletes nothing on
  its own.
- **Delete Due Entries…** removes the due entries for good after one
  confirmation that names how much is freed at most. Exactly the entries
  shown when the button was clicked are covered — a threshold changed
  meanwhile never adds to them. Entries of your own quarantine are deleted
  by the app; entries of the system's quarantine go to the helper as one
  batch with a single Touch ID prompt, and only when the helper is set up
  and current. Entries only root may delete stay for the Terminal and are
  named. Each deletion is the same checked purge as for a single entry and
  appears in the history; whatever stayed is listed with its reason.
- **Settings › Quarantine.** After how many days an entry is suggested for
  deletion: 30, 60, 90 (default), 180 or 365 days, or never. Shared with
  `launchkeeper quarantine list --suggest-after-days`.
- **Helper 0.3.0** reads the sizes of its own (root-owned) quarantine, where
  the app cannot look into every folder. Read-only, numbers only, no
  Touch ID; the helper measures only its own quarantine and follows no link.
  One measurement takes at most 30 seconds; what it does not reach stays
  “at least”.

## [1.4.0] — 2026-12-15

Needs LaunchKeeperKit 0.15.0. The helper stays at 0.2.0.

### Added
- **History.** A new view at the bottom of the sidebar lists what
  LaunchKeeper really ran: every action from the app, through the helper
  and from the Terminal (`--apply`), by day, with the result — done,
  failed or refused. Pop-up menus narrow it down by period, action and
  result. The detail column shows the message of a failure or refusal
  with what to do, and leads to the quarantine entry of the run (**Show
  in Quarantine**) and to the inventory. Plans that were not run and a
  cancelled Touch ID prompt are not history. The history begins with
  this version.
- **The queue remembers results across a restart.** A finished item whose
  steps are no longer in memory shows **Result according to the
  history**: result, time, who ran it, the quarantine entry, and **Show
  in History**.
- **Settings › History.** How long the history is kept: 3, 6, 12
  (default) or 24 months or unlimited. Older months are deleted as a
  whole; a shorter setting that would delete something asks first. The setting is shared with `launchkeeper history --keep-months`.

### Changed
- What the helper runs is recorded by the app: the helper (root) does not
  write into your home folder.

## [1.3.0] — 2026-12-13

Needs LaunchKeeperKit 0.14.0. The helper stays at 0.2.0: its interface is
unchanged, and the app checks a plan before it sends anything.

### Added
- **Preflight check.** Every plan is checked step by step before it is
  shown, without changing anything (kit 0.14): is the file still there,
  may it be moved, is it locked, is it another app's data that macOS
  protects, is the service still loaded. The finding stands below its
  step. A step that cannot work makes the plan "Cannot run like this":
  **Run** is unavailable, the sheet says what to do — **Open Full Disk
  Access** when that is the cause — and **Check again** plans anew. Not
  one step runs and no quarantine entry is created. Until now the app
  found out by running: one queue of app leftovers produced 26 failed
  items and 40 empty quarantine entries (2026-11-01).
- **The queue does not start what cannot work.** After **Check plan** such
  an item is listed under **Failed or refused** with the reason in words
  ("Full Disk Access is missing — nothing changed") instead of "ready".
- **Settings › Full Disk Access.** Shows whether macOS lets LaunchKeeper
  move other apps' data (granted, not granted, could not be determined),
  with the way to the setting. LaunchKeeper still does not ask for the
  access at launch; only this section and a blocked plan point to it.

## [1.2.2] — 2026-12-12

### Changed
- **Quarantine titles in words.** An entry for a removed item showed the
  kit's key as its title — `helper:com.microsoft.office.licensingV2.helper`
  read like a defect (TJ: "ein seltsamer Eintrag"). The kind is spelled out
  now: "Helper tool …", "Startup item …", "Shell startup …" and so on.
- **Terminal-only entries say why.** An entry of your own quarantine that
  concerns a place outside your home folder has no checkbox and no Restore
  button; the detail column now explains that in a sentence. The command
  it offers to copy carries `--apply` — without it the command line only
  showed the plan.

### Fixed
- Planning an action before the first inventory had a Background Task
  Management dump could make macOS ask for administrator authentication:
  the engine's own scan ran `sfltool dumpbtm`. With the helper set up, the
  dump now comes from there, as it does for the inventory. The same
  dialog could also appear when an action was planned while the watch or
  a refresh was reading a fresh dump: both shared one "use the kept dump"
  flag. Actions now work on a copy of the dump with a flag of their own.
- Planning can be cancelled: with a slow Background Task Management the
  sheet could not be left for minutes.
- The helper refused a purge of an entry in your own quarantine with the
  restore command. It names the purge command now, with `--apply`. The
  helper's interface is unchanged and its version stays 0.2.0 — no restart
  of the helper is needed.

## [1.2.1] — 2026-11-01

### Changed
- **Quarantine view like every other view** (TJ: "unübersichtlich, keine
  direkte Auswahl, ich muss immer zuerst aufklappen"): a list with
  selection, grouped by what each entry holds right now — read from the
  disk, not from the manifest's "applied-fail(5)": in the quarantine,
  incomplete ("N of M paths"), empty (nothing moved), restored. The detail
  column shows kind, state with an explanation, store, every path with its
  state, the reasons, and Restore / Show in Finder / Delete for good.
- **Remove empty entries** (toolbar, with confirmation): deletes the
  entries of your own quarantine that hold no file — failed attempts —
  as you, without Touch ID.
- **Queue: open, failed and done apart.** Failed or refused items have
  their own section with the cause in words, "Try again" (back to open)
  and "Remove from the list"; when macOS refused another app's data, the
  footer says so and opens Full Disk Access. The detail of a failed item
  explains it even after a restart (the run's outcome is not kept, the
  status is). The action sheet's failed result gives the same hint.

### Fixed
- App leftovers in `~/Library/Containers` failed with a cut-off English
  "stopped at: /bin/mv -- …" and nothing said why: macOS protects other
  apps' data, also after the app is gone, unless LaunchKeeper has Full
  Disk Access. Now named, with the way to grant it.
- LaunchKeeperKit 0.13.1: a run that moves nothing keeps no empty
  quarantine entry (every retry used to add one).

## [1.2.0] — 2026-11-01

### Added
- **Delete for good from the Quarantine view** („Endgültig löschen…“ on every
  entry) — until now only `launchkeeper quarantine purge` in Terminal. The
  usual sheet shows the plan first, a red "cannot be restored" notice, and a
  button named for what it does ("Delete for good"); Return never triggers
  it. One entry at a time, not queueable.
  - Entries of the helper's root-owned quarantine go through the helper,
    with Touch ID every time; it deletes only entries it verifies as its own.
  - Entries of your own quarantine that are yours through and through (app
    leftovers, for example) the app deletes itself — kit 0.13 plans them
    without `sudo`.
  - Entries of your own quarantine with root-owned files (a package
    uninstall run from the CLI) stay a Terminal job, like restoring them;
    the sheet says why and offers the command.

### Changed
- LaunchKeeperKit 0.13.0. Helper unchanged (0.2.0).

## [1.1.4] — 2026-10-31

### Added
- English documentation in `docs/en/`: the manual in ten chapters, the
  feature reference and "How LaunchKeeper is built", every UI label taken
  from the app's English strings. The help window and Help › "Open Handbook …"
  open the manual in the interface's language. `Scripts/release.sh` checks
  both handbook links and both files of every linked chapter.

### Fixed
- The introduction's "Beenden" button showed "Quit" in English (it shared
  its string with the app's quit command); it is now „Schließen“ / "Close".
- Two English tooltips named their buttons differently from the buttons:
  "Remove done" in the queue, "Clear marks" in the selection panel.

## [1.1.3] — 2026-10-31

### Added
- User documentation in `docs/` (German, like MailKeeper's): a handbook in
  ten chapters in the order you need them, a function reference with every
  function, where it is and its limits, and "Wie LaunchKeeper gebaut ist"
  with diagrams. The help window links each chapter to its part of the
  handbook ("Im Handbuch weiterlesen"), Help › "Handbuch öffnen …" opens it.
  `Scripts/release.sh` refuses to publish while the handbook link does not
  answer or a linked chapter file is missing.

### Changed
- Category names in the German interface are German ("Hintergrunddienste
  (launchd)", "Geplante Aufgaben" …); the English interface and the command
  line keep the English ones.
- Help, introduction and Settings say "Hintergrundaufgaben" like the rest of
  the interface (was partly "Hintergrundverwaltung").

### Fixed
- Help and introduction no longer claim that removing always means the
  quarantine: an orphaned launch entry is deleted after a backup of the
  launch folders; the plan names the way back. Settings no longer list
  "deleting for good from the quarantine" among the helper's actions — the
  app does not offer it (the command line does).

## [1.1.2] — 2026-09-30

### Changed
- With ticked rows, the detail column shows the selection panel on top and,
  below it, still the explanation of the clicked row (resizable divider);
  before, the panel replaced it (TJ).

### Fixed
- The toolbar buttons of the Pakete, App-Reste and Quarantäne views explain
  themselves on hover; "Neu prüfen" in App-Reste says it only searches the
  leftovers again, not the inventory.

## [1.1.1] — 2026-09-30

### Fixed
- Introduction (TJ's test of 1.1.0): a step outlines everything its card
  talks about — all three toolbar buttons, all four rows under "Ansichten",
  the watch row and the watch switch. The sidebar scrolls the row a step
  talks about into view first, and the watch and queue steps open their view,
  so the card points at the row instead of falling back to the middle of the
  window. The views and toolbar cards list their items one per line; the
  watch card and the help say where the watch is switched on.

## [1.1.0] — 2026-09-30

### Added
- Help: Help › "LaunchKeeper-Hilfe" (⌘?) opens a help window with chapters —
  overview and workflow, the inventory and its symbols, the views, actions and
  safety, the helper, the queue, watch and notifications, keyboard shortcuts,
  the command line and frequent questions — and a search over all of it.
  German and English, like the rest of the app.
- Introduction at launch: step by step it outlines the parts of the window
  (sidebar, list, detail column, toolbar, views, watch, queue) and explains
  them in a card next to them; welcome, helper and end come as a sheet. It
  opens hidden columns it needs and falls back to a sheet where a card cannot
  appear. Switch it off in the introduction ("Beim Start zeigen") or in
  Settings › Hilfe; Help › "Einführung zeigen" and Settings start it again.

### Changed
- LaunchKeeper has one main window. Opening it again (menu bar, a
  notification, the Help menu) brings it forward, also when minimized.
- The quarantine view names the real way to delete for good (`launchkeeper
  quarantine purge` in Terminal) instead of a feature to come.

## [1.0.0] — 2026-09-28

The first stable release: every planned phase is done and the acceptance
test on a second Mac passed (installation, updates, helper, Touch ID, the
queue, the watch, the CLI from Homebrew).

### Changed
- Far fewer Touch ID prompts. Reading Background Task Management (`sfltool
  dumpbtm`) makes macOS ask for administrator authentication — on launch,
  ⇧⌘R, "Jetzt prüfen" and, with the watch on, every ten minutes. With the
  helper set up, the helper reads it as root and nothing is asked. Without
  the helper, the watch's periodic check reads it fresh at most every six
  hours (a cancelled dialog counts as a read); file events still trigger
  quick rescans at once. If the helper is there but fails, the kept dump is
  used instead of asking, and the watch waits six hours before trying again.
- Needs launchkeeper 0.12.2.

### Security
- Privileged helper 0.2.0 with a new read-only call, `readBTM`, that asks
  for no authorization. Trust decision: it hands back only the system's
  sections (UIDs below 500) and the caller's own — the caller's UID comes
  from the XPC connection — never other users' login items. On a Mac with
  several users, a user without administrator rights can therefore see the
  system-wide background items through LaunchKeeper without a dialog; most
  of them are readable from /Library anyway. Only the team-signed app can
  call the helper.

### Added
- Settings › Beobachtung explains the most common reason for a missing
  banner: macOS suppresses banners while the screen is shared or mirrored
  (found in the acceptance test on a second Mac used via Screen Sharing).

## [0.3.5] — 2026-09-28

### Added
- Notifications can be checked from the app. Settings › Beobachtung shows
  what macOS allows ("Mitteilungen laut macOS": allowed, not allowed, not
  asked yet, allowed without banners) and offers "Test-Mitteilung senden",
  "Mitteilungseinstellungen öffnen" (LaunchKeeper's page in System Settings)
  and, while undecided, "Erlaubnis anfragen".
- Every watch record says what became of its notification — only what can
  be measured: refused by macOS (with its error), handed over and listed in
  the Notification Center or not, released for display while LaunchKeeper
  was in front, clicked — or why none was sent (own action, removal,
  notifications off, not allowed). Found on a second Mac, where a
  notification went missing without a trace. The permission line refreshes
  when you come back from System Settings.

## [0.3.4] — 2026-09-28

### Fixed
- The queue's buttons were truncated in a narrow column ("Erledigte e…",
  "Alle ausfüh…"). The footer now wraps onto two or three rows instead, and
  every queue button (also "Herausnehmen", "Markierung aufheben", "Jetzt
  prüfen", the add buttons of the selection panel) names itself and explains
  what it does on hover.

## [0.3.3] — 2026-09-28

### Changed
- Network listeners queued "by hand" are no longer ticked off automatically.
  A listener is in the inventory only while its program runs, so its
  disappearance may just mean the program quit. The row says so and the
  user ticks it off (and can open it again even when it is gone).

### Fixed
- The saved queue is read item by item: an entry this version cannot read
  (for example one written by a newer version before a downgrade) drops
  alone instead of emptying the whole queue. Whenever something could not be
  read, the file is kept unchanged as `queue-unreadable-<date>.json` next to
  `queue.json` (owner-only) and the queue shows a notice once. If that copy
  cannot be made, the app does not save the queue in that session, so the
  only copy is never overwritten.

### Security
- `queue.json` and its copies are created owner-only (0600) from the first
  byte instead of being written and then restricted, and the app's support
  folder is set to 0700.
- Note: versions before 0.3.3 lose the whole queue when they meet an entry
  they cannot read — downgrading below 0.3.3 may empty it.

## [0.3.2] — 2026-09-27

### Added
- Rows already in the queue are marked in their view: a queue symbol instead
  of the checkbox (blue open, green done, orange refused), whose help names
  the queued action; a click takes the row out of the queue again. The
  detail column says "In der Warteschlange: …" with "Herausnehmen". A
  background row with only some components queued keeps its checkbox and
  shows "x/y".

### Security
- Privileged helper 0.1.9 (launchkeeper 0.12.1): it refuses entries that
  belong to one user (user domain, per-user extension elections, config
  files in a home) — those the app changes itself; a system daemon whose
  program lives in a home stays removable. Uninstalls through the helper
  refuse packages that would move files out of places a non-root user can
  change (/Users, temp directories, /Volumes, /opt/homebrew, or any
  directory on the way not owned by root or writable by everyone), and it
  restores nothing into such places.

## [0.3.1] — 2026-09-27

### Added
- **By hand** in the queue: entries neither the app nor the helper may change
  (login items and background items macOS manages, system extensions, kernel
  extensions, listening programs) can be queued too. The queue shows what to
  do and opens the right place in System Settings; "Check now" reads
  everything afresh (⌘R reuses the cached background-items state) and ticks
  off what is gone or switched off, or you tick it yourself. An incomplete
  scan never counts a missing entry as done. Apple's own entries are never
  offered. (A queue with by-hand items cannot be read by 0.3.0 after a
  downgrade.)

## [0.3.0] — 2026-09-27

### Security
- **Privileged helper 0.1.8: root keeps nothing in your home any more.**
  Four independent reviews (Fable) found that the helper, running as root,
  worked with paths inside `~/Library/Application Support/launchkeeper`,
  which any process of your user can change — renames and symlinks between
  root's check and root's write could redirect a chown, a restore or a
  snapshot onto system files, i.e. a way to root. Present since the helper
  arrived in 0.1.0; fixed now:
  - The helper keeps its quarantine, backups and config snapshots in a tree
    only root can write: `/Library/Application Support/launchkeeper`. It
    creates it when missing and checks the whole chain before every request.
  - It removes and snapshots only in `/Library/LaunchAgents` and
    `/Library/LaunchDaemons`; snapshots never follow symlinks and are never
    more readable than the original.
  - It restores only its own entries, after checking ownership and meaning
    (each file goes back exactly where it came from — never into your home
    or /System). Entries in your own quarantine (made by the CLI or by
    older versions) are restored in Terminal; the app shows the command.
- Earlier in this release cycle (helper 0.1.7): no chown into the home, no
  restore of user-owned entries as root (superseded by the above).

### Added
- Batch processing: tick entries in any view (inventory, background, packages,
  app leftovers, quarantine); the detail column then offers the possible
  actions with "n of m" and adds them to the **queue** (bottom of the sidebar).
  In the queue every entry's action can be switched or the entry removed;
  "Check plan" works out all of them against ONE scan, "Run all" asks for
  Touch ID once for every administrator step, shows progress per entry and
  overall, can be stopped after the entry in progress, and a failure does not
  stop the rest. Finished actions can queue their way back (enable ↔ disable,
  restore from the quarantine). The queue survives a restart.
- Uses launchkeeper 0.12 (batches: one scan instead of one per entry;
  the root-owned tree) and a batch call in the privileged helper.

## [0.2.0] — 2026-09-27

### Added
- English. The app follows the system language: German or English; any
  other language falls back to English. All 312 texts of the interface —
  views, next steps, verdicts, risk hints, notifications, menus, settings —
  plus the Touch ID / password prompt of the helper.
- `Localization/Localizable.xcstrings` (String Catalog, editable in Xcode) as
  the single source of translations; `Scripts/localize.sh` collects the
  strings through the compiler and `--check` fails CI when one lacks an
  English translation.

### Changed
- Privileged helper 0.1.4: brings the prompt of its authorization rule up to
  date (German and English) on existing installations; the rest of the rule
  is left as it is.

Messages that come from the launchkeeper engine (plans, refusals, gate
reasons) stay English in both languages, as in the CLI.

## [0.1.1] — 2026-09-27

The first update through Sparkle — it exists to prove the update path.

### Changed
- Privileged helper 0.1.3 (no functional change): after the update the app
  runs the helper from the new bundle; an older helper still running is
  detected and restarted, as since 0.1.0.
- Releases are built by GitHub Actions from the tag (notarized, stapled,
  Sparkle-signed); a manual probe run checks the pipeline without publishing.
- README: installation via Homebrew (`brew install --cask tietjen/tap/launchkeeper-app`).

## [0.1.0] — 2026-09-27

First public test release.

### Added
- Inventory of everything that starts automatically (LaunchAgents/Daemons,
  login items, extensions, helpers, cron, shell startup, network listeners,
  profiles …) with categories, search, badges and an Apple filter.
- Basic and expert detail view: what an entry is, whether it runs, who signed
  it, where it came from, what it really executes — and the next steps.
- Dedicated views: background items (as in System Settings), installer
  packages, leftovers of removed apps, the quarantine, the watch.
- Actions with a plan first and verification after: disable/enable, move
  leftovers and working launch plists into the quarantine, restore, uninstall
  packages — the same gate as the CLI, no bypass.
- Privileged helper (SMAppService) for administrator steps: Touch ID or
  password each time, only "operation + entry", never commands.
- Watch: file-system events and a periodic full check report new or changed
  entries as notifications; LaunchKeeper's own changes are labelled, not
  notified. Menu-bar item while watching, optional launch at login.
- "Copy hash for VirusTotal" for programs (no upload, no network).
- In-app updates via Sparkle (EdDSA-signed, notarized DMGs from GitHub).
