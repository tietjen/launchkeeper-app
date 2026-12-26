# Feature reference

*Deutsch: [Funktionsreferenz](../funktionen.md)*

Every feature by area: **where** it is, **what** it does, **where its limit** lies. For looking
things up — for learning there is the [manual](manual/), for understanding
[How LaunchKeeper is built](architecture.md).

Two terms come up often: the **background tasks** (Background Task Management, BTM for short) are
the list in which macOS keeps apps' login items and background services. The **dump** is the list
of background tasks as read by `sfltool dumpbtm`.

- [Window and views](#window-and-views)
- [Overview](#overview)
- [Inventory and detail column](#inventory-and-detail-column)
- [Actions](#actions)
- [Queue](#queue)
- [Watch and notifications](#watch-and-notifications)
- [Helper](#helper)
- [Quarantine](#quarantine)
- [Settings](#settings)
- [Help and introduction](#help-and-introduction)
- [Keyboard shortcuts](#keyboard-shortcuts)
- [Limits and fixed values](#limits-and-fixed-values)
- [What LaunchKeeper does not do](#what-launchkeeper-does-not-do)

## Window and views

| What | Where | Limit |
|---|---|---|
| **Main window** | — | There is **one** main window (since 1.1.0). Opening from the menu bar, a notification or the Help menu brings it to the front, even from the Dock. Minimum size 980 × 560. Since 1.6 it opens on the *Overview* (before: on “All entries”). |
| **Sidebar** | left | at the very top *Overview* (since 1.6), then the sections *Inventory* (All entries, New since last look — since 1.6, only while something is new —, Orphaned), *Categories*, *Views* (Background, Packages, Apps — since 1.7 —, App leftovers, Quarantine, Watch) and *Batch processing* (Queue, History). The counts follow **Hide Apple**, not the search — they stay put while you type. |
| **Categories** | sidebar | only categories with entries: Launch Items, Login Items & Background, App Extensions, System Extensions & Kexts, Privileged Helper Tools, Scheduled, Legacy Persistence, Shell Startup, Plug-in Directories, Network, Profiles / MDM, Privacy (TCC). **Scheduled** also shows launchd services with a schedule. The command line uses the same category names. |
| **Inventory table** | center | Columns: checkbox, icons (at most three), Name, Category, Origin, Signature, Path. All except checkbox and icons are sortable; default: Name ascending. The selection is tied to the stable key and survives a rescan. |
| **Search** | toolbar, only in inventory views | searches name, label, key, path, program, bundle ID, team and app; case does not matter |
| **Hide Apple** | toolbar | default **on**. If you jump to an Apple entry (watch, notification, **Show in inventory**), it switches itself off. |
| **Basic / Expert mode** | toolbar, *View › Expert mode* (⌥⌘E) | is remembered; applies to the inventory's detail column |
| **Rescan** | toolbar, *View* (⌘R) | reuses this session's dump of the background tasks; locked while a scan is running |
| **Full rescan** | *View* (⇧⌘R) | also queries the background tasks again (`sfltool dumpbtm`) — the first time after a longer idle period can take minutes |
| **Status bar** | bottom, floating | appears only while scanning (with progress text) or when the inventory is incomplete — then it names the sources that did not answer |
| **Overview** (since 1.6) | sidebar, first entry | the start page — see [Overview](#overview) |
| **Background** | sidebar › Views | the same list as *System Settings › General › Login Items & Extensions*: **Open at login**, then one row per app or developer with a switch (on, off, mixed, App, –). An orange mark flags components that are off via launchd — invisible in System Settings. Entries without a developer have their own section. |
| **Packages** | sidebar › Views | installer receipts (`pkgutil`): Package, Version, Installed, Files, Missing, Entries. **Only with missing files** shows only packages that are missing something. |
| **Apps** (since 1.7) | sidebar › Views | every app from `/Applications` and `~/Applications` (kit 0.17), read the first time the view is opened, with its signature (team, app groups; about 1 s) — read-only, no tick boxes, no actions. Row: icon, name, bundle ID (with the path when two apps share a name), number of entries that start on the app's behalf. Search in name, bundle ID, team, path; **Only apps that start something**; **Read apps again**. Below: **Not in the application folders** (bundle elsewhere or “missing”) and **No app**. The entries follow **Hide Apple** and every rescan. Detail column: bundle ID, version, team, location; **Starts automatically** (entry, category, reason, certain/likely, **Show in inventory**); **Belongs to the app** in the levels Certain · Likely · Unclear with kind and rule per line and the notes “Probably holds your data”, “With a caveat”, “Lies in a system folder”. An app's ledger is worked out when the app is selected and holds until **Read apps again**. Documents, Desktop, Downloads, Pictures, Music, Movies, Public, iCloud Drive, cloud storage, `/Volumes` and `/Users/Shared` never appear in it. The app looks into containers only with Full Disk Access. |
| **Updates of other apps** (since 1.10) | *Apps* view: toolbar **Check for updates**, **Only apps with an update**; detail column, *Update* section | Kit 0.20 (`UpdateChecker`, like `launchkeeper updates`). Sources: Sparkle feed in the bundle, Mac App Store receipt, Homebrew cask; precedence store > feed > cask. Local facts (source, address asked) are read when the view opens, **without network**; asking happens **only on a click**, the first time after a confirmation that names the number of apps and the addresses. Result: row with **Update**, summary above the list, *Update* section with installed → offered version, source, how to update (the app itself · App Store · `brew upgrade --cask …` to copy), date, link to what is new (HTTPS only) and **pre-check** (passed · not verifiable with reasons · the App Store verifies itself). The check downloads nothing and replaces nothing. Results last until quit; an answer counts only while all local facts of the app are the same (path, identifier, version, build, feed, cask version). Overview: tile **Updates** under *To do*, only after a check with hits |
| **Updating an app** (since 1.11) | *Apps* view: detail column, *Update* section, **Update…**; *Quarantine* view: **Bring back the old version…** | Kit 0.21 (`AppUpdateInstaller`, like `launchkeeper update`). Offered for Sparkle with a passed pre-check and for Homebrew with a known cask; never for App Store apps and never for LaunchKeeper itself. The dialog explains first; **Verify only** (Sparkle) downloads, verifies, discards; **Update** replaces only if everything holds (Ed25519 against the installed app's key, same identifier, newer version, valid signature, same maker, notarized), atomic swap, old version into the quarantine. One run at a time, not while the queue runs; the dialog cannot be closed during a run. Homebrew: `brew upgrade --cask`, no way back. Bringing back: plan first, then the swap; the entry then holds the newer version and can be deleted |
| **App ledger in the background** (since 1.8) | Settings › App ledger; *Apps* view | the switch **Keep the ledger in the background** (default: off) registers the service `LaunchKeeperAgent` with macOS (a login item of LaunchKeeper). It runs from login on, also without the app open, as the user, without any interface. An update at the start, whenever a name appears or disappears in a folder the rules read, and every 6 hours. Writes `~/Library/Application Support/launchkeeper/ledger` (one file per app). In *Apps*: **In the ledger since**, per line **Already there when the app came on record** · **Since the app was new** · **Came later — first seen …**, the section **Deleted, with leftovers** (apps without a bundle of which something still exists; detail: last version, former location, noticed on, existing entries). State in Settings: off · running · turned on, no report yet · waiting for approval · still running the older version (then **Restart service**; automatic when the app starts). The same ledger as `launchkeeper ledger`. |
| **Watch while the app is closed** (since 1.9) | Settings › Watch while the app is closed; *Watch* view | the switch **Also watch while LaunchKeeper is closed** (default: off; needs the service from “App ledger”). The service keeps its reference on disk and checks when an autostart location changes (5 quiet seconds, at most once a minute), every 30 minutes and after every login. Reports what is new or changed as a notification from LaunchKeeper (a click opens the entry; more than three changes = one summary notification). While the app's own watch runs, only the app reports. No macOS background tasks (Touch ID), no signature checks, no access to your folders. State: Settings and the line “While the app is closed: …” in the Watch view. |
| **App leftovers** | sidebar › Views | loads the first time it is opened (about 30 s: LaunchServices, Spotlight, app folders) — never on its own; until then the Overview shows the tile “App leftovers” with “?” under *State* (since 1.6). Shows only apps that are **provably** gone; **Also show present/unclear** shows all verdicts. **Check again** searches only the leftovers again, not the inventory. |
| **Quarantine** | sidebar › Views | both quarantines in one list — see [Quarantine](#quarantine). Detail column per entry (since 1.2.1). |
| **Watch** | sidebar › Views | the count counts new and changed entries that LaunchKeeper did not cause itself |
| **Queue** | sidebar › Batch processing | the count counts open entries |
| **History** (since 1.4) | sidebar › Batch processing | what was really run — app, helper, Terminal — by day; pop-up menus for period (7/30/90 days, 12 months, Everything), action, result (done · failed · refused); detail column with the message, **Show in Quarantine**, **Show in Inventory**; **Reload** |
| **Check for Updates …** | *LaunchKeeper* menu | only in the installed app (a bundle with an update feed); dimmed in a developer build |

## Overview

Since 1.6. The start page: the first entry in the sidebar; the window opens on it.

| What | Where | Limit |
|---|---|---|
| **Tile** | sections *To do* and *State* | title, a number or a word, one sentence about it. A click opens the list behind the number (or Settings); tiles without a destination cannot be clicked. Orange = look at it, red = problem, green = fine. The Overview changes nothing. |
| **To do** | upper section | a tile only when something is behind it, in this order: **Inventory incomplete** (names the sources, no destination) · **New since last look** (→ list “New since last look”) · **Orphaned** (→ “Orphaned”) · **Items with a problem** (failed or refused in the queue → Queue) · **Items open** (not run yet, including “By hand” items not ticked off → Queue) · **Quarantine: due** (count, threshold in days, size once measured → Quarantine) · **App leftovers** (only after the check, and only if deleted apps left files behind → App leftovers) · **Helper** (waiting for approval, or an old version is still running → Settings). A helper that was never set up is not a “to do”. |
| **Nothing to do** | section *To do* | when no tile applies: “No new entries, nothing orphaned, no open items, nothing due in the quarantine.” During the first scan instead “Reading the inventory …” |
| **State** | lower section | always: **Inventory** (number of entries — follows **Hide Apple** —, last read → All entries) · **Quarantine** (entries, size → Quarantine) · **Watch** (on / off, noticed changes that were not LaunchKeeper's → Watch) · **App leftovers** only while not checked (next row) · **Helper** (off · waiting for approval · needs a restart · ready with version → Settings) · **App ledger** (since 1.8: off · running, last brought up to date · waiting for approval · older version · not reporting → Settings; while the service runs: Apps) · **Full Disk Access** (granted · not granted · ? → Settings) |
| **App leftovers: not checked yet** | tile *App leftovers* under *State* | as long as the app leftovers check has not run: “?” and “Not checked yet. A click opens the view and checks which deleted apps left files behind — that takes about half a minute.” The check does **not** start on its own — only when the view is opened. Afterwards the tile disappears; under *To do*, “App leftovers” appears only if something was found. |
| **Right column** | next to the Overview | **New since last look**: the new entries with name and category, at most **12**, below them “Show all N”; a click shows the entry in the inventory. “Mark as seen”, “Last marked as seen” with the time; with nothing new “Nothing new.” |
| **New since last look** | tile, sidebar › Inventory, right column of the Overview | entries that have appeared since the last “Mark as seen”. The sidebar row only appears while something is new; the list is a slice of the inventory (same table, detail column, checkboxes). The first scan after installing 1.6 only sets the starting point — nothing is new then. Compares scan with scan, so it does not need the watch. Only new entries, no changed or vanished ones; entries LaunchKeeper restores itself count too. The count follows **Hide Apple**. Network services (entries that exist only while their program runs) do not become new again with every restart of the program once seen. After an incomplete scan, the entries of the source that did not answer are not reported as new later. |
| **Mark as seen** | toolbar of the Overview (while something is new) and of the list “New since last look”, right column of the Overview | “New since last look” starts again at zero. This changes **nothing** about the entries. New entries that **Hide Apple** currently hides stay new — you have not seen those. |
| **Saving** | automatic | `~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/seen.json`: only the keys of the seen entries and the time; created readable only by you (0600, folder 0700), never sent anywhere. If the file is missing or unreadable, the next complete scan sets a new starting point. |

## Inventory and detail column

### The icons in the list

| Icon | Means | Limit |
|---|---|---|
| ⚠︎ orange | **Orphaned** — the source is provably missing | — |
| leaf, gray | **Leftover** — only an entry in the background tasks remains | replaces **Orphaned** when both apply; macOS cleans up such entries itself |
| signature, red | **Not signed** | — |
| eye, yellow | **Worth a look** | a hint to check, **not** a malware verdict |
| pause, gray | **Disabled** | launchd override, pluginkit choice, commented-out cron line … |
| play, green | **Running** right now | — |

### The check hints

| Hint (core) | In the app |
|---|---|
| `third-party-plist-runs-system-binary` | third-party entry runs a macOS program |
| `shell-interpreter-service` | starts a shell or interpreter |
| `unsigned-executable` | program is not signed (or only ad hoc) |
| `temp-or-hidden-path` | program lives in a temporary or hidden folder |
| `user-writable-daemon-binary` | system service whose program can be changed without administrator rights |
| `downloads-executable` | program is started straight from “Downloads” |

### Detail column

| What | Where | Limit |
|---|---|---|
| **Basic mode** | right, default | traffic light (Nothing unusual · Leftover · Worth a look · Orphaned), one sentence in plain language, the facts (running, signed by, from package …) and the **Next steps**. **Show all details** expands the expert sections for this one entry. |
| **Expert mode** | ⌥⌘E | identity and state, Files (with **Show in Finder**), Finding, Origin & signature, Control (level, actions, mechanism, reason), Sources, all metadata |
| **Verify signature thoroughly** | Expert mode › Origin & signature | on demand, not during the scan: `codesign --verify --strict`, Gatekeeper, Hardened Runtime, certificate chain, SHA-256 |
| **Next steps** | Basic mode | only what the check allows: Remove · Disable (reversible) · Enable again · Move into quarantine · Copy hash for VirusTotal · Show in Finder · **Not controllable here** with the reason. A lock marks steps that need administrator rights. |
| **Run…** | on a next step | opens the plan sheet (see [Actions](#actions)) |
| **Copy command** | on a next step without an app action | the `launchkeeper` command without `--apply` — in the Terminal it first shows the plan |
| **Copy hash for VirusTotal** | next step | only for program code (Mach-O or the main program of a bundle); not for configuration files and not for Apple's platform paths (`/System`, `/usr`, `/bin`, `/sbin`). No network: the hash only lands on the clipboard. |
| **Selected rows** | checkbox in every view | at the top of the detail column the **selection panel** (“N selected”), below it still the explanation of the clicked row (movable divider, since 1.1.2) |
| **In the queue: …** | detail column | if the entry is in the queue, a note names the action; **Take out** takes it out again |

## Actions

Every action goes through the same sheet: **plan** (dry run, nothing changes) → **Run** (second
click) → **verified result**.

| What | Where | Limit |
|---|---|---|
| **Disable** | Next steps, queue | only for active entries; reversible with Enable |
| **Enable again** | Next steps, queue | only for disabled entries |
| **Remove** | Next steps, queue | only if the check allows it — for launchd entries only for **orphaned** ones. A leftover goes into the quarantine; an orphaned launch file is deleted, after a backup has been made. |
| **Move into quarantine** | Next steps (after **Disable**), queue | for working entries: first disabled, then the launch file moves into the quarantine. The program itself stays. |
| **Move leftovers into quarantine** | App leftovers | never through the helper (the “app is gone” check needs the user's LaunchServices); if the plan would need administrator rights, the sheet shows the Terminal command. Data in `~/Library/Containers` (and `Group Containers`) needs **Full Disk Access** for LaunchKeeper — without it macOS refuses the move, and the run stops at the first refused step. If it moved nothing, since kit 0.13.1 no empty quarantine entry is left behind. |
| **Restore from quarantine** | Quarantine, queue | see [Quarantine](#quarantine) |
| **Delete for good** | Quarantine › detail column; since 1.6 also the queue | the only action with no way back — see [Quarantine](#quarantine) |
| **Uninstall package** | Packages › detail column, queue | **always** needs administrator rights. Takes only files that still come unchanged from the package; changed and shared ones stay. Everything goes into the helper's quarantine. |
| **Remove receipt** | Packages, when none of its own files are left | forgets the installer receipt; a copy stays in the quarantine |
| **Plan sheet** | after **Run…** | each step in words, the command below it; notes from the core and the way back. It cannot be cancelled during planning and execution. Why **Run** is missing is always shown visibly below the plan. |
| **Preflight check** (since 1.3) | plan sheet, queue | checks every step without changing anything: file still there, movable, locked (immutable flag), another app's data without Full Disk Access, service still loaded. The finding stands below the step (red blocks, orange is a note). Sees only what can be established without touching anything; what the helper may do, it checks once more itself. |
| **Cannot run like this** (since 1.3) | plan sheet | with a red finding: **Run** unavailable, explanation, **Open Full Disk Access** (when that is the cause), **Check again**. No step runs, no quarantine entry is created. |
| **Run (Touch ID)** | plan sheet | appears when the plan has steps with administrator rights and the helper is set up, allowed and in this app's version |
| **Without the helper** | plan sheet | button **Set up helper** or **Allow in System Settings**, **Open Settings**, and the Terminal command with `--apply` to copy |
| **Outdated helper** | plan sheet | **Restart helper**; until then the app sends it nothing |
| **Helper ran nothing** | result | **Restart and try again** then recomputes the plan |
| **Incomplete** | result | since 1.2.1 with an explanation when the cause is known; if macOS denies access to `~/Library/Containers`, also **Open Full Disk Access** |
| **While the queue is running** | plan sheet | **Run** is locked until the run is over |
| **Log** | — | the app's own actions: `~/Library/Logs/launchkeeper/operations.log` (the same file as the command line); the helper's actions: `/Library/Logs/launchkeeper/operations.log` |

What needs administrator rights is decided by the same core as in the Terminal: system services
(launchd domain `system`), launch files under `/Library/`, system-wide login scripts, the
firewall, quarantine leftovers outside your home folder, and every package uninstall. App
extensions (pluginkit) and your crontab need none.

## Queue

| What | Where | Limit |
|---|---|---|
| **Selecting** | checkboxes in Inventory, Background, Packages, App leftovers, Quarantine | checkboxes are separate per view and survive switching between views. A Background row stands for its components. |
| **Tick all (n)** (since 1.6) | toolbar of every view with checkboxes (lists of the inventory, Background, Packages, App leftovers); in Quarantine since 1.13 in the action bar above the list; ⇧⌘A | ticks every row the view **shows right now** (filter and search narrow it) that can be ticked and is not in the queue yet; n counts what is left, disabled at 0. In *App leftovers* only apps that are really gone — even with **Also show present/unclear** on. Runs nothing — the right column then offers the fitting actions; **Clear selection** removes the checkmarks. |
| **Add to queue** | right column, as soon as something is selected | one button per possible action with “n of m” — only the entries the action fits. Afterwards the used checkboxes disappear. |
| **Add to the queue as “By hand”** | right column | for selected entries without an automatic action; **never** for Apple's own |
| **Queued rows** | in every view | a queue icon instead of the checkbox (blue open, green done, orange refused or failed); a click takes the row out. A Background row with only some of its components queued shows “x/y”. |
| **One target, one entry** | — | an entry is never in the queue twice; adding it again replaces the action |
| **Sections** | list | since 1.2.1: **Open**, **Failed or refused**, **Done**, **By hand** (before, one section “Automatic”); empty ones are left out |
| **Reason in the row** | row | “failed: …”/“refused: …” with a short reason in words when known (“macOS denies access — Full Disk Access missing”, “nothing left to do”), otherwise the core's message |
| **Failed or refused** | section footer | says that these entries did not run, or not completely, and names the common cause (Full Disk Access) when it applies. Buttons **Open Full Disk Access** (only then), **Try again** (failed and refused back to open; **Run all** then tries them once more), **Remove from the list** (nothing is run) |
| **Detail of a failed entry** | right column | a **Failed** or **Refused** section: explanation, the unchanged **Message**, **Open Full Disk Access** / **Try again** / **Remove from the list** — also after a restart (the run's outcome is not kept, the state is) |
| **Changing the action** | row in the queue | among the actions the entry offers; the plan is checked again |
| **Check plan** | bottom | computes all open entries in **one** pass — one scan for all Disable/Enable/Remove. Rejected and failed ones are checked again. |
| **Run all** | bottom, ↩ | checks open plans first. Then all entries with administrator rights in **one** call to the helper with **one** Touch ID prompt that states the number — then the rest. One failure does not stop the others. If **Delete for good** items are pending, a confirmation comes first (next row). |
| **Confirmation before deleting for good** (since 1.6) | after **Run all** | only when open **Delete for good** items are among them: “Several items delete for good” / “1 item deletes for good”; the text lists the entries by name — “Deleted from the quarantine for good: … This cannot be restored. The other items run along as usual.” —, up to **8** names, then “and N more”. Only **Run all** in the confirmation starts the run — so ↩ on **Run all** never deletes unasked. Exactly what was confirmed is deleted: a **Delete for good** item that was not confirmed for this run is refused (“not confirmed — deleting for good only runs after your confirmation”). The confirmation holds for one run — an item refused or failed earlier and a queue reloaded after a restart are asked about again. |
| **Touch ID cancelled** | — | if all administrator entries come back as “not authorized”, the rest do not run either: “not run — authentication cancelled” |
| **Without the helper** | — | entries with administrator rights are rejected with a reason; the rest run |
| **Stop** | bottom, during the run | after the current entry; the rest is reported as “not run”. Also applies to the part in the helper. |
| **Order** | — | first all steps with administrator rights, then the rest; within each, Remove, Disable and Enable before Restore and Uninstall. An entry gets only one action per run. |
| **Note on overlaps** | row | if a package is queued for uninstall and at the same time an entry from that package, the row says that the entry's action becomes unnecessary |
| **Add ways back (n)** | bottom, after a run | only for entries finished **in this session**: Disable ↔ Enable, and Restore for everything that went into the quarantine; there is none for **Delete for good** |
| **By hand** | own section | instructions and a button to the right place in System Settings. Checked off automatically when a **complete** scan no longer finds the entry, or an entry that was active when queued is now off; with an incomplete scan only “off” counts. |
| **Check now** | *By hand* section | scans afresh, including the background task switches that ⌘R takes from the cache |
| **Network services** | *By hand* section | are **never** checked off automatically — a program that has quit also disappears from the list; you check them off (and reopen them) yourself |
| **Clear** | bottom | with a confirmation; nothing is run, what has been run stays run |
| **Remove finished** | bottom | takes out successful and checked-off entries; open, rejected and failed ones stay |
| **Saving** | automatic | `~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/queue.json`, readable only by you (0600, folder 0700). Entries and states are saved, not the plans; an interrupted run is back to “open” after launch. |
| **Unreadable entries** | note at the top | an entry this version cannot read (say, from a newer one) is dropped on its own. The file stays unchanged next to it as `queue-unreadable-<date>.json`; if this copy cannot be created, LaunchKeeper does not save the queue until the next launch. |

## Watch and notifications

| What | Where | Limit |
|---|---|---|
| **Watch on/off** | *Watch* view (switch at the top), Settings › Watch, menu bar (**Turn off watch**) | the setting works even without an open window; when you turn it on, macOS asks once for permission to send notifications |
| **Immediately** | — | when something writes to an autostart location (LaunchAgents/-Daemons, PrivilegedHelperTools, StartupItems, SystemExtensions, paths.d, Applications folders, loginwindow, crontab, shell startup files …), LaunchKeeper rescans after **5 s** of quiet — with the stored dump of the background tasks |
| **Regularly** | — | a full comparison every **10 minutes**. With the helper always with a fresh dump of the background tasks; without it at most every **6 hours** (macOS asks for Touch ID for it — a cancelled dialog counts too) |
| **Comparison** | — | against the last **complete** inventory; an incomplete one is never compared (“Last check incomplete, not compared”). Apple's own entries and pure run states (running, loaded) do not count. |
| **Own changes** | list | what LaunchKeeper changed itself (also up to **30 s** after an action) is listed with “by LaunchKeeper” and **never** reported |
| **List** | *Watch* view | newest first, at most **200**; **Clear list** clears only the display, not the log file. At launch the app reads the latest entries from the log. |
| **Log** | — | `~/Library/Logs/launchkeeper/watch.log` — the same JSON lines as `launchkeeper watch` |
| **Entry detail** | right column | category, path, identifier, changed fields, when and why it was noticed, what became of the notification; **Show in inventory** |
| **Notification** | macOS | only for **new** and **changed** entries, not for own ones and not for removals. A click opens the entry (or the watch, if it is gone). |
| **What became of the notification** | Detail › Noticed › Notification | only what can be measured: not sent and why, rejected by macOS (with error), handed over and in Notification Center or not, released while LaunchKeeper was in front, clicked. Applies to this session, at most **200** entries. |
| **Menu bar** | eye, while the watch is on | state, the last **5** changes by others, **Open LaunchKeeper**, **Turn off watch**, **Quit LaunchKeeper** |
| **Launch at login** | Settings › Watch | via `SMAppService.mainApp`; LaunchKeeper then opens its window and keeps watching when you close it |
| **Turning off** | — | forgets the baseline; the next time you turn it on, it takes a new one |

## Helper

| What | Where | Limit |
|---|---|---|
| **Setting up** | Settings (⌘,) › Helper for administrator rights, or in the plan sheet | then allow it in *System Settings › General › Login Items & Extensions*, then **Check again**. LaunchKeeper never sets it up by itself. |
| **State** | Settings | set up and allowed · waiting for your approval · not set up · not found (app not started from its bundle); plus the version |
| **Removing** | Settings | administrator actions no longer work afterwards; scanning asks for the background tasks by itself again |
| **Restart helper** | Settings, plan sheet | appears when a different version than the app's is running; until then the app sends it nothing |
| **Touch ID / password** | macOS dialog | anew for **every** execution, no grace period; the queue asks once per run and states the number; **Delete Due Entries…** (since 1.5) asks once for all due entries of the system quarantine |
| **What it runs** | — | Disable, Enable, Remove, Move into quarantine for system-wide entries — it removes and backs up launch files only in `/Library/LaunchAgents` and `/Library/LaunchDaemons`; Restore and Delete for good only of its own quarantine entries; package uninstall |
| **What it rejects** | — | a user's entries (user domain, app extensions, files in the home folder) — the app changes those itself without administrator rights; moving from places that non-administrators can change (`/Users`, temporary folders, `/Volumes`, `/opt/homebrew`, any folder on the path that does not belong to root or is writable by everyone) |
| **Tools** | — | only `launchctl`, `rm`, `cp`, `mv`, `mkdir`, `defaults`, `pkgutil`, `cksum` and `socketfilterfw`, at fixed paths; any other step is rejected |
| **Reading the background tasks** | on every fresh scan | as root, without Touch ID; returns only the system-wide sections and your own, never those of other users |
| **Reporting the size of the quarantine** (since 1.5, helper 0.3.0) | *Quarantine* view | read-only, without Touch ID; only for its own quarantine, follows no link; only numbers come back (entry name → bytes, number of files, whether complete), no paths and no file names. The app cannot name a path. At most 30 seconds per measurement. |
| **Updates** | — | comes with the app; quits after **60 s** of idle time, launchd starts the new version on the next call |
| **Storage** | — | quarantine, backups and configuration copies under `/Library/Application Support/launchkeeper` (only root writes there); log under `/Library/Logs/launchkeeper` |

## Quarantine

| What | Where | Limit |
|---|---|---|
| **Two quarantines** | *Quarantine* view | your own (`~/Library/Application Support/launchkeeper/quarantine`, the same as the command line's) and the helper's (`/Library/Application Support/launchkeeper/quarantine`, owned by root) — in one list, newest first |
| **List with selection** | list | since 1.2.1 like the other views: a click shows the entry in the detail column, nothing is expanded |
| **Row** | list | checkbox (see *Selecting*), title (package, the app's bundle ID or entry), the kind below it (“App leftovers”, “Package uninstalled”, “Entry removed”), state, size (since 1.5) and date on the right |
| **Size** (since 1.5) | row (between state and date), introduction, detail column | the space allocated on disk for the entry's whole folder (moved files, receipt copies, manifest) — the most that **Delete for good** can free; files that share blocks are counted in full. “…” while it is being measured; no size for empty and restored entries. In the introduction the total: “N entries take up” / “1 entry takes up”. “at least 3 MB” = a lower bound, part of it could not be read — only in the system quarantine; there the app asks the helper for the exact sizes, without a usable helper the lower bound stays. Measured in the background each time the list changes, when an entry's state changes (for example after a restore), after a queue run and on **Reload**; the measurement never follows links. The helper measures for at most 30 seconds; what it does not reach stays “at least”. A helper answer that is itself only a lower bound does not replace the app's own count. |
| **Due** (since 1.5) | list, topmost section | **Due — older than N days (size)**: entries that are older than the threshold and still hold files — only there, in no other section. Only a suggestion: nothing is ever deleted on its own because of its age. Not due: entries still marked as a run in progress (`planned`), restored ones, empty ones and those without a readable date. Detail column in orange: “Older than N days — suggested for deletion. Nothing is deleted on its own.” Threshold: Settings › Quarantine |
| **Sections** | list | by what the entry holds **right now** — read from disk, not from the status in the manifest: **In the quarantine** (all paths there), **Incomplete — only part arrived** (“N of M paths”), **Empty — nothing moved** (with an explanation below), **Restored** |
| **Detail column** | right column | title, **Kind**, **State**, **Created** (since 1.5 with the age: “· 104 days old”), **Size** (since 1.5), **Store** (“your quarantine” / “System quarantine (helper)”), an explanation of the state; **Paths** with an icon per path (in the quarantine or not) and **Package receipt forgotten**, if a receipt is included; **Reasons** (the evidence, such as why the app counts as deleted) |
| **Restore…** | detail column | opens the plan sheet; missing for empty and restored entries. The helper's entries go through the helper (Touch ID), your own with files in the home folder without administrator rights. |
| **Terminal only** | detail column | an entry of **your** quarantine that would have to put back files outside your home folder (from the command line or an older version): **Copy command** gives `launchkeeper quarantine restore <name> --apply` (since 1.2.2 with `--apply` and a sentence saying why there is no button here) |
| **What the helper puts back** | — | only entries it created itself, after checking ownership and meaning: every file exactly to its origin, never to `/System`, never into your home folder, never to places users can change |
| **Show in Finder** | detail column | the entry's folder |
| **Delete for good…** | detail column | since 1.2; opens the plan sheet: one step `rm -rf -- <entry folder>`, the number of paths, red notice “Cannot be restored …”. Run with **Delete for good** or “Delete for good (Touch ID)” — by click only, never with ↩. The helper's entries are deleted by the helper (only its own, Touch ID every time); your own that are yours through and through by the app without administrator rights; yours with files only root may delete only by the Terminal (`launchkeeper quarantine purge <name> --apply`). For a single entry; restored entries too. Several at once: next row |
| **Delete for good** (several, since 1.6) | right column with ticked entries, under **Add to queue** | next to **Restore from quarantine**; puts one item per entry into the queue. Entries only the Terminal can delete stay out — the counter shows “n of m”; only what can still have a checkbox counts (an entry restored meanwhile drops out). Below it “Deleting for good has no way back. The queue asks once more before it runs.” Nothing is deleted before the queue runs, after its confirmation; entries of the system quarantine through the helper with the run's one Touch ID prompt. Complements **Delete Due Entries…**, which deletes only due entries directly. |
| **Delete Due Entries… (n)** (since 1.5) | action bar above the list (since 1.13, the toolbar before) | only when something is due; n counts only what can be deleted this way. Disabled while the queue is running. Confirmation “Delete N due entries for good?” / “Delete 1 due entry for good?” with, as applicable: “This frees up to X.” (left out while not measured yet) · “The files are gone afterwards — there is no way back.” · “For the system’s quarantine (N), macOS asks once for Touch ID or your password.” · “Not included (N): entries in the system’s quarantine — the helper is not set up or not up to date.” · “Not included (N): entries only root may delete — those go one by one in Terminal.”; it runs only with **Delete for good**. The confirmation covers exactly the entries that were due at the click; what is no longer due or no longer there when you confirm is skipped — the set can only shrink. “Up to”: allocated space; if files share blocks, less is freed. Your own entries the app deletes itself, one after the other, without Touch ID; the system's go to the helper as **one** batch — one prompt for all (“LaunchKeeper wants to delete N quarantine entries for good.”). Per entry the same as **Delete for good…**: the same checks, a line in the log, a record in the History. Afterwards “N entries deleted for good. Up to X freed.” / “1 entry deleted for good. …” or “N of M entries deleted for good.” with every entry that stayed and the core's reason (if a deletion stopped halfway, also with the note on where the rest lies — it is no longer listed in the view); “N were no longer due or no longer there in the meantime and were kept.” / “Nothing deleted — the entries are no longer due or no longer there.”; if the authentication was cancelled, “The authentication was cancelled — the system’s entries were kept.” |
| **Not included** (since 1.5) | section “Due”, confirmation | entries of your own that only root may delete: stay under “Due”, do not count on the button; below the section “N of them can only be deleted by root: those go one by one in Terminal — “Delete for good…” in the detail column gives the command.” (known only once the sizes have been measured). System entries without a set-up, up-to-date helper: not tried at all; if only such entries are due, no confirmation opens, instead “The due entries are in the system’s quarantine. For those the helper must be set up and up to date (Settings › Helper).” |
| **Remove empty entries (n)** | action bar above the list (since 1.13, the toolbar before) | since 1.2.1; only when **your** quarantine has empty entries. With a confirmation; deletes only entries without any file (failed attempts), as you, without Touch ID; afterwards “n empty entries removed.” Empty entries of the system quarantine not in one go — those one at a time with **Delete for good…** |
| **Ticked: Restore (n) · Delete for Good (n) · Clear selection** (since 1.13) | action bar above the list, second line, only with checkboxes set | n counts how many of the ticked entries the action fits: Restore without updates and without what only goes back in Terminal; Delete for Good without what only root may delete; both without what is in the queue already. Only adds to the queue; the checkmarks of the queued entries go, the others stay. Afterwards “n added to the queue” with **Open queue** |
| **Right click on a row** (since 1.13) | list | **Tick** / **Untick** · **Restore — Add to Queue** · **Delete for Good — Add to Queue** (on a ticked row for all ticked entries, with the count; otherwise for that row alone; grayed out where it does not fit) · **Take out of the queue** (instead of the three, when the entry is there) · **Show in Finder** · **Tick all (n)** |
| **Reload** | toolbar | reads the entries again and measures their size (since 1.5), for example after changes in the Terminal |
| **Selecting** | checkbox | only for entries that can be restored in the app — not for empty, restored or **Terminal only** ones. **Tick all (n)** (since 1.6, ⇧⌘A) ticks all of these that are not in the queue yet. |

## Settings

Settings (⌘,) have seven sections:

| Section | Content |
|---|---|
| **Helper for administrator rights** | state, version, Set up helper / Allow in System Settings / Remove, Check again, Restart helper for an outdated version |
| **Full Disk Access** (since 1.3) | state (granted · not granted · could not be determined), **Open in System Settings**, **Check again**. Display and signpost only — you grant the access in System Settings; LaunchKeeper does not ask for it at launch. |
| **Watch** | **Watch for new autostart entries**, **Notify about new or changed entries** (default **on**), **Notifications according to macOS** (allowed · not allowed · not asked yet · allowed, but without banners), **Send test notification**, **Ask for permission** (only while undecided), **Open notification settings**, the note about banners during screen sharing, **Launch at login** |
| **History** (since 1.4) | **Keep**: 3, 6, 12 (default) or 24 months or unlimited; **Show in Finder**. Older months are deleted as a whole; shortening asks first when that would delete something. |
| **Quarantine** (since 1.5) | **Suggest for deletion**: after 30, 60, 90 (default), 180 or 365 days, or never. Older entries with files are listed in the *Quarantine* view under “Due”; “never” turns the suggestion off. LaunchKeeper deletes nothing on its own. The same setting as `launchkeeper quarantine list --suggest-after-days N` (0 = never); stored in `~/Library/Application Support/launchkeeper/quarantine-settings.json`. |
| **Help** | **Show introduction at launch** (default **on**), **Show introduction now**, **Open Help** |
| **Updates** | version and build, **Check for updates automatically**, **Check for updates now** — only in the installed app |

## Help and introduction

| What | Where | Limit |
|---|---|---|
| **LaunchKeeper Help** | *Help* (⌘?), Settings › Help | its own window, **10** chapters (Overview, The Inventory, The Views, Actions and Safety, The Helper, The Queue, Watch and Notifications, Keyboard Shortcuts, Command Line, Frequently Asked Questions), search across all texts; each chapter links to the matching part of the documentation — **Keyboard Shortcuts** to the [Keyboard shortcuts](#keyboard-shortcuts) section of this reference, the others to a chapter of the manual |
| **Open Handbook …** | *Help* | this manual on GitHub — in German or English, like the interface; so does “Read more in the handbook” in every help chapter |
| **Introduction** | at first launch, *Help › Show Introduction*, Settings › Help | **10** steps: 7 as a card on the window (sidebar, list, detail column, toolbar, views, watch, queue), welcome, helper and end as a sheet. It opens hidden columns and scrolls the sidebar to the matching row; if a card does not appear after **1 s**, the step comes as a sheet. Starts by itself once per session; can be switched off in the introduction (**Show at launch**) and in Settings. |
| **Language** | — | interface, help and the helper's Touch ID dialog in German or English according to the system language, otherwise English. In German the categories have German names (the command line uses the English ones). Messages from the core (plans, refusal reasons) are in English in both languages, as on the command line. |

## Keyboard shortcuts

| | |
|---|---|
| ⌘R | Rescan (stored dump of the background tasks) |
| ⇧⌘R | Full rescan, including the background tasks |
| ⇧⌘A | Tick all rows of the view (since 1.6) |
| ⌥⌘E | Basic or Expert mode |
| ⌘, | Settings |
| ⌘? | LaunchKeeper Help |
| ↩ | in the plan sheet: Run (not for **Delete for good**) · in the queue: Run all (before **Delete for good** items the confirmation comes first) |
| esc | in the plan sheet: Cancel |

## Limits and fixed values

| | |
|---|---|
| Regular comparison of the watch | 600 s (10 minutes) |
| Quiet period after a file change | 5 s (plus 2 s of coalescing by FSEvents) |
| Fresh dump of the background tasks without the helper (watch) | at most every 6 hours |
| Own change after an action ends | 30 s |
| Watch list | 200 entries |
| Remembered notification results | 200, this session only |
| Entries in the menu bar | 5 |
| `sfltool dumpbtm` during scanning and in the helper | 150 s (environment variable `LAUNCHKEEPER_BTM_TIMEOUT`) |
| App waiting for the helper's dump | 200 s |
| Waiting for a helper action | 900 s; for a queue run 3,600 s |
| Version query to the helper | 5 s |
| Idle time after which the helper quits | 60 s |
| Entries per helper run | 500 |
| Dialog text of a run | at most 200 characters, must state the number when there is more than one entry |
| Target of a request | at most 1,024 bytes, no control characters, does not start with “-” |
| Attempts in the Touch ID / password dialog | 3, no grace period |
| System-wide sections of the background tasks | UIDs below 500 |
| App leftovers check | about 30 s |
| New entries in the right column of the Overview | 12, above that “Show all N” |
| Names in the confirmation before deleting for good (queue) | 8, then “and N more” |
| Introduction | 10 steps, 1 s until the fallback sheet |
| Help | 10 chapters |

## What LaunchKeeper does not do

- **Switches that macOS manages itself** — login items and background services in the background
  tasks, system and kernel extensions, configuration profiles, privacy permissions, programs that
  accept network connections. For these there is **By hand** in the queue.
- **Entries from Apple** (`com.apple.*`) and everything under `/System` — read only, even with
  administrator rights.
- **Deleting for good without your explicit click** — for a single entry after the plan and
  never with ↩; due entries (since 1.5) in one go only after a confirmation of their own; in the
  queue (since 1.6) only after a confirmation before the run. Nothing is ever deleted on its own
  because of its age.
- **Changing entries because you have seen them** — “Mark as seen” only remembers that you have
  looked.
- **Uploading anything** — not even to VirusTotal. The only thing that goes to the network is the
  update check.
- **Showing other users' entries** — the helper does not hand them out.
- **Sending commands to the helper** — it accepts only “what to do with which entry” and plans by
  itself.
