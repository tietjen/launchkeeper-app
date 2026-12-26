# The views

*Deutsch: [Die Ansichten](../../handbuch/03-die-ansichten.md)*

The list of all entries answers the question “What starts here?”. For other questions,
LaunchKeeper has dedicated **views** — in the sidebar under **Views** and, at the very bottom, the
**Queue** and the **History**. At the very top of the sidebar, since 1.6, is the **Overview**:
the start page that says where there is something to do. Each starts with a gray sentence that
says what it shows and what you can do there.

| View | The question behind it |
|---|---|
| **Overview** (since 1.6) | What deserves my attention right now — and what state is LaunchKeeper itself in? |
| **Background** | Which app may do what in the background — and why is something off? |
| **Packages** | What did an installer leave behind? |
| **Apps** (since 1.7) | What belongs to an installed app — and what starts on its behalf? |
| **App leftovers** | What remained of deleted apps? |
| **Quarantine** | What did LaunchKeeper take away, and how does it come back? |
| **Watch** | What is new or has changed? |
| **Queue** | What should be done in one go? |
| **History** (since 1.4) | What did LaunchKeeper really run — and how did it end? |

## Overview

Since 1.6. The **Overview** is the first entry in the sidebar, and the window opens on it. It
has two sections, **To do** and **State**. Every tile gives a number or a word and, below it,
one sentence saying what that means. **A click on a tile opens the list behind the number.**
The Overview itself changes nothing.

### To do

A tile appears here only when something is behind it — in this order:

| Tile | What it says | A click opens |
|---|---|---|
| **Updates** | how many apps have a newer version — only after a check you started in “Apps” | [Apps](#updates-of-other-apps) |
| **Inventory incomplete** | which source did not answer during the scan; ⇧⌘R tries again ([chapter 2](02-the-inventory.md#when-the-inventory-is-incomplete)) | nothing — the tile only informs |
| **New since last look** | how many entries have appeared since you last marked the inventory as seen ([chapter 2](02-the-inventory.md#new-since-last-look)) | the list **New since last look** in the inventory |
| **Orphaned** | how many entries point to a program that no longer exists | **Orphaned** in the inventory |
| **Items with a problem** | what failed or was refused in the queue ([chapter 6](06-the-queue.md#failed-or-refused)) | the **Queue** |
| **Items open** | what is in the queue and has not run yet — including what you are to do by hand and have not ticked off | the **Queue** |
| **Quarantine: due** | how many entries are older than the threshold, the threshold in days and — once measured — what they take up; a suggestion to delete, nothing more ([below](#due-entries)) | the **Quarantine** |
| **App leftovers** | how many deleted apps left files behind — only after the app leftovers have been checked (see [State](#state)) | **App leftovers** |
| **Helper** | the helper is waiting for your approval in System Settings, or an old version is still running after an update ([chapter 4](04-the-helper.md)) | **Settings** |

Orange tiles are something to look at, red ones a problem (**Inventory incomplete**, **Items
with a problem**, **Helper**). A helper you never set up is not a “to do” — that is your choice
and only shows under **State**.

With nothing to show, it says **Nothing to do**: “No new entries, nothing orphaned, no open
items, nothing due in the quarantine.” While the first scan is running it says “Reading the
inventory …”.

### State

These tiles are always there — the tile **App leftovers** only as long as the app leftovers
have not been checked:

| Tile | What it says | A click opens |
|---|---|---|
| **Inventory** | the number of entries and when the inventory was last read; “…” while the first scan is running | **All entries** |
| **Quarantine** | the number of entries and what they take up, or “The quarantine is empty.” | the **Quarantine** |
| **Watch** | **on** or **off**; when it is running, whether and how many changes it noticed that were not LaunchKeeper's ([chapter 7](07-watch.md)) | the **Watch** |
| **App leftovers** | **?** — “Not checked yet. A click opens the view and checks which deleted apps left files behind — that takes about half a minute.” | **App leftovers**, and the check starts |
| **Helper** | **off** (not set up), **!** (waiting for your approval, or needs a restart) or **ready** with the version | **Settings** |
| **App ledger** (since 1.8) | **off**, **running** with the time of the last update, **!** (waiting for your approval, or still running an older version) or **?** (turned on but not reporting back) — see [The ledger in the background](#the-ledger-in-the-background) | **Settings**; while the service runs, the **Apps** view |
| **Full Disk Access** | **granted**, **not granted** or **?** when it cannot be told right now ([chapter 9](09-security-and-privacy.md#full-disk-access)) | **Settings** |

As in the sidebar, the number of entries follows **Hide Apple**.

LaunchKeeper does not check the [app leftovers](#app-leftovers) on its own: the check takes
about half a minute and looks into other apps' folders, so it starts only when you open the
view. After that the tile disappears from **State**; under **To do**, **App leftovers** appears
only if deleted apps left files behind.

### The right column

Next to the Overview, the right column shows **New since last look**: the new entries with name
and category — at most twelve, below them **Show all N**. A click on a name shows the entry in
the inventory. Below are **Mark as seen** and **Last marked as seen** with the time; with
nothing new it says “Nothing new.”

**Mark as seen** is also in the Overview's toolbar while something is new. It changes nothing
about the entries — “New since last look” just starts again at zero
([chapter 2](02-the-inventory.md#new-since-last-look)).

## Background

This view rebuilds what macOS shows under **System Settings › General › Login Items &
Extensions** — the same list, with what is behind it.

- **Open at login** — apps that you (or they themselves) added as login items.
- **Allow in the Background — apps and developers** — one row per app or developer, as in
  System Settings, with the state of the switch on the right:

  | Display | Meaning |
  |---|---|
  | **on** (green) | allowed to run in the background |
  | **off** (gray) | switched off in System Settings |
  | **mixed** (orange) | some of the components on, some off |
  | **App** (blue) | the app itself is registered as a background item |
  | **–** (gray) | nothing registered — neither components nor the app itself |

- **Allow in the Background — no developer** — entries for which macOS knows no developer,
  mostly unsigned tools or scripts. System Settings names them after the program that starts
  them; that is why names like “bash” or “arch” show up there several times. LaunchKeeper writes
  in the second line what is actually behind them.

### Switch or launchd

An entry can be switched off in two ways, and System Settings shows only one of them:

- **The macOS switch** — the one you flip in System Settings. This view shows it as “on” or
  “off”.
- **A launchd setting** — this is how LaunchKeeper (or `launchctl disable`) switches off a
  service. System Settings doesn't see it: it can say “on” there while the service still does
  not start. LaunchKeeper marks such rows with an **orange exclamation mark** (“At least one
  component is disabled via launchd — invisible in System Settings”).

### The detail column

For a row, the right column shows the traffic light, the facts (app or developer entry, team,
number of components) and below them **Components** — each with its state, plus “launchd: off”
and “running” where that applies.

Under the next steps:

- **Toggle in System Settings** — **Open** takes you to the right place. macOS manages this
  switch itself; LaunchKeeper does not write there.
- **Show “…” in inventory** — jumps to the individual component in the list of all entries.
  There it can be controlled on its own, for example disabled via launchd.

## Packages

Installer packages (`.pkg`) leave a **receipt**: a list of all the files they installed. This
view shows every receipt on the Mac with **Package** (the exact package ID), **Version**,
**Installed** (date), **Files**, **Missing** and the **Entries** in the inventory that belong to
the package.

If files are missing, the program was usually deleted already — for example dragged to the
Trash — and the receipt was left behind. The **Only with missing files** button in the toolbar
shows only such packages.

The detail column judges by the package's **own** files. Shared folders like `/Applications`
that a receipt lists don't count — they always exist.

| Finding | Meaning |
|---|---|
| “Installed package” | all of its own files are there |
| “Partly still installed” | some are missing (“… of … own files missing”) |
| “Install receipt without files …” | the program is gone, only the receipt stayed |

Below that is what **starts automatically** with the package, and one of two steps:

- **Uninstall (preview)** — as long as files are still there. Only what is still **unchanged**
  from the package is taken; modified files and files shared with other packages stay. What is
  taken goes into the quarantine and can be restored. Only when nothing of its own is left is the
  receipt forgotten too.
- **Remove receipt** — when all files have long been missing. LaunchKeeper forgets the receipt
  and puts a copy into the quarantine.

Both need administrator rights and run through the helper ([chapter 4](04-the-helper.md)). The
plan shows beforehand, file by file, what moves and what stays
([chapter 5](05-changing-entries.md)).

> An app bundle that has updated itself since installation stays **entirely** in place. Taking
> out the unchanged half would leave a broken app.

## Apps

Since 1.7. This view turns the question around: not “What starts here?” but “What belongs to
this app?”. It shows every app from the application folders (`/Applications` and
`~/Applications`) — and it **only explains, it changes nothing**.

The first time it is opened, LaunchKeeper reads the apps and their signatures (“Reading the
installed apps and their signatures …”); that takes about a second. Each row gives name and
bundle ID; on the right is the number of inventory entries that start on the app's behalf. If two
apps share a name, the path is shown as well. The search field looks in name, bundle ID, team and
path; **Only apps that start something** hides all others. **Read apps again** reads the
application folders once more — the inventory is still read by **Rescan** (⌘R).

Under **Not in the application folders** are entries whose app lies elsewhere (a helper in the
Library, an app from Homebrew, a developer build) or no longer exists (**missing**), and at the
very bottom **No app**: shell profiles, path entries and services that belong to no bundle. Which
entries you see here follows **Hide Apple**.

### The detail column

At the top are bundle ID, version, team and location. Two lists follow.

**Starts automatically** names the inventory entries that start on the app's behalf — with the
category, the reason and a word for how sure the tie is. **Show in inventory** opens the entry
under **All entries**; explanation and actions are there.

| Reason | Meaning | How sure |
|---|---|---|
| lies inside the bundle | the entry's program or file lies inside the app | certain |
| registered by the app | the background-task record names the bundle | certain |
| the app is the host | the app carries the system extension or is the authorized client of the helper | certain |
| carries the bundle ID | the entry is named exactly like the app | certain |
| registered under the app's name | macOS gives only the name, not the place | likely |
| identifier starts with the bundle ID | e.g. `com.vendor.app.helper` for `com.vendor.app` | likely |
| only app of this team | the entry is signed by the same team, and that team has exactly one app installed | likely |

**Belongs to the app** is the app's ledger: what on disk belongs to it, in three levels.

| Level | What it holds |
|---|---|
| **Certain** | Carries exactly the app's bundle ID (`Preferences/<bundle ID>.plist`, `Caches/<bundle ID>` …) is a container whose metadata names it, or a service that runs code from the bundle or names the app as associated. |
| **Likely** | Matches by the start of a name, a label or an app group — usually right, but not provable. |
| **Unclear** | Only the name matches. Listed for you to look at, never as a suggestion. |

Each line gives the path, the kind (preferences, caches, container …) and the rule that ties it
to the app. Three notes may be added:

- **Probably holds your data** — a container with a Documents folder, for example. Such a line
  is never suggested for removal.
- **With a caveat** — the tie is not unambiguous, for example because two apps carry the same
  bundle ID, the bundle ID has only two parts, or the entry is a link. With a caveat a line is
  “likely” at most. In expert mode the reason is shown.
- **Lies in a system folder** — changing it would need administrator rights.

A right-click on a line offers **Show in Finder** and **Copy path**.

> **Your folders never appear in this list.** Documents, Desktop, Downloads, Pictures, Music,
> Movies, Public, iCloud Drive, other cloud storage, external volumes and “Shared” are left out —
> even if the app put something there. The principle of this view: rather suggest too little
> than too much.

Without [Full Disk Access](09-security-and-privacy.md#full-disk-access) LaunchKeeper does not
look into other apps' containers — macOS would ask otherwise. Every container then counts as
“holds your data”.

Nothing can be removed from this view yet. To get rid of an app, delete it as usual; what it
leaves behind is then found by the [App leftovers](#app-leftovers) view.

### Updates of other apps

Since 1.10 the view also says which apps have a newer version. **Check for updates** in the
toolbar asks each app's update source:

| Source | How LaunchKeeper recognises it | Who is asked |
|---|---|---|
| **The vendor's feed (Sparkle)** | the app names an update feed in its bundle | the vendor's server, one request per app |
| **Mac App Store** | the bundle holds an App Store receipt | Apple, with the identifiers of all store apps in one request |
| **Homebrew** | a cask installed the app | `formulae.brew.sh`, one request per cask |

Apps without a recognisable source are not asked about anywhere; they say “No known update
source”.

**The check runs only when you start it** — never by itself, not at launch, not on a timer. The
reason: every address that is asked learns that the app is installed on a Mac with your IP
address. Before the first check LaunchKeeper therefore shows how many apps and which addresses
would be asked — every single one, in a list. Even before that, without any request, each app's detail column says where its
updates would come from and who would be asked.

After the check:

- Above the list stands the result: how many apps have an update, how many are current, how many
  sources did not answer.
- The row of an app with a newer version carries **Update**. **Only apps with an update** in the
  toolbar hides everything else; when none is left, it switches itself off.
- The detail column's **Update** section shows the installed and the offered version, the source,
  how you install the update (in the app itself, in the App Store, or with the Homebrew command to
  copy) and — when the source names them — the date and a link to what is new.
- **Pre-check:** LaunchKeeper adds whether the update **could be verified before it replaces the
  app**. “Passed” means: feed and download come over HTTPS, the installed app carries an update
  key, and the feed names a signature (for Homebrew: the cask a checksum). “Not verifiable” names
  what is missing. The pre-check only reads what the sources state — nothing is downloaded or
  actually verified yet.

The results last until you quit the app; after an update, **Read apps again** reads the new
version and the old notice disappears.

#### Updating

Since 1.11. Where an update can be verified, the **Update** section has the button **Update…**:
for apps with a Sparkle feed when the pre-check passed, and for Homebrew apps when the cask is
known. App Store apps are updated by the App Store. The button opens a dialog that first says what
will happen; nothing runs before your click there.

- **Verify only** (Sparkle) downloads the update, runs every check and discards it again. The app
  is not touched.
- **Update** downloads, verifies and replaces the app — only if every check holds: the download
  carries the signature of the key in the **installed** app, it is the same app from the same
  maker in a newer version, its signature is valid, and macOS accepts it as notarized. The dialog
  shows each check on its own line, in the tool's words (English, as `launchkeeper update` prints
  them).
- The old version goes into the **Quarantine** (kind "App updated (old version)"). There, **Bring
  back the old version…** swaps the two versions again — the plan first, then the swap. Data the
  new version already converted does not come back.
- For Homebrew, LaunchKeeper runs `brew upgrade --cask`: with no way to pass a password and no
  way back, because Homebrew keeps no old version.

The app must not be running. macOS checks the new version once more at its first launch and asks
whether you want to open it; macOS may first ask for the "App Management" permission for
LaunchKeeper. Refused: running apps, other users' apps, installer packages, feeds without a key,
and LaunchKeeper itself.

For apps that update themselves but were installed through Homebrew, Homebrew often knows only
the version of back then. LaunchKeeper therefore compares with the version the app itself states
and adds that it also updates itself.

### The ledger in the background

Since 1.8. What stands above is a look at **now**: LaunchKeeper searches for what belongs to the
app at this moment. Two things a single look cannot know — **since when** something has been
there, and **what an app left behind that no longer exists**. That is what the ledger in the
background is for.

You turn it on under **Settings › App ledger** with **Keep the ledger in the background**. A
small service then starts at login and keeps running while LaunchKeeper is closed. It brings the
ledger up to date

- once when it starts,
- as soon as a **name** appears or disappears in one of the folders where apps keep their
  things — a new preferences file, a new container, a new background service, a new app,
- and every six hours.

Saving an existing file does not cause an update. One update takes a few seconds. Only the
update every six hours notices an app that was updated in place, and apps in subfolders of the
application folders.

With the ledger running, the view shows more:

- At the top of the detail column: **In the ledger since**.
- Every line under **Belongs to the app** carries a clock with one of three notes:

  | Note | Meaning |
  |---|---|
  | **Already there when the app came on record** | The entry was there when the ledger first saw the app — and the app had been installed for longer by then, or the ledger had just gone more than 36 hours without an update. Nobody knows when the entry came into being. |
  | **Since the app was new** | The app turned up between two updates no more than 36 hours apart, and the ledger had not known it before — not in another place either. The entry was there at the first update after that. |
  | **Came later — first seen …** | The entry has been with the app since that update. Mostly because it came into being while the app was in use; but it may also be that a rule ties it to the app only now — because the service has Full Disk Access by now, say, or another app with a similar identifier was deleted. |

- At the very bottom of the list, **Deleted, with leftovers** appears: apps whose bundle is gone
  but of which something still lies on disk. The detail column names the last version, where the
  app was, when the deletion was noticed, and every line that still existed at the last update —
  with kind, rule and level as for an installed app. A leftover no longer counts as **certain**
  once it was gone in between and came back (the app cannot have made it) or once an installed
  app lays claim to it. Once nothing is left, the app disappears from the list.

The ledger **does not guess who wrote a file**. An entry is in it because one of the rules above
ties it to the app; the date says since when that has been the case. “First seen” therefore
means exactly that: the update found the entry for the first time at that moment — it may have
come into being up to six hours earlier, or longer if the Mac was off or the service turned off.

**State** in Settings says how the service is doing:

| State | Meaning |
|---|---|
| off | The service is not turned on. |
| running | The service is there and current. |
| turned on, no report yet | Just turned on — click **Check again** after a few seconds —, or the service no longer runs. |
| waiting for your approval in System Settings | “LaunchKeeper” is switched off under System Settings › General › Login Items & Extensions. |
| still running the older version … | After an update of the app the old service is still running. LaunchKeeper restarts it when it opens; **Restart service** does it by hand. |

When you turn it on, macOS reports that LaunchKeeper added a background item, and lists the
service under Login Items as “LaunchKeeper”. It also appears in LaunchKeeper's own inventory.
What the service may and may not do is in
[chapter 9](09-security-and-privacy.md#the-ledger-service). The command line reads and keeps the
same ledger: `launchkeeper ledger`.

## App leftovers

When you delete an app, its settings, caches and data stay behind in `~/Library` (and sometimes
in `/Library`). This view looks for them.

The first time you open it, LaunchKeeper checks which apps are **really** gone — in the
Applications folders, with LaunchServices and with Spotlight (“Checking which apps are really
gone — LaunchServices, Spotlight, app folders …”). That takes about half a minute. Until then
the [Overview](#overview) shows the tile **App leftovers** with “?” under **State** (since
1.6); a click on it opens this view.

Each row shows the bundle ID, the size and the verdict. At first, only what provably belongs to
a deleted app is shown (verdict `gone`, orange).

### Verdict and reasoning

The detail column shows the verdict with its reasoning:

| Heading | Verdict |
|---|---|
| “Leftovers of a deleted app” | the app is no longer installed — with the evidence for that and what shows it was an app |
| “Data of an installed app” | the app is still there, with the reason |
| “Cannot be attributed reliably” | the verdict is uncertain, for example because another app from the same vendor is still installed |
| “Data of a tool or framework” | no app found — but nothing shows it ever was an app |

The bar is deliberately high: if Spotlight doesn't answer, that means “uncertain”, never “gone”.
And without traces of a real app (sandbox container, saved window state, settings typical of
graphical apps), a folder does not count as an app leftover.

**Also show present/unclear** in the toolbar additionally lists everything that is not clearly
gone — useful when you want to know why something is **not** offered. **Tick all** (since 1.6,
⇧⌘A) ticks only the apps that are really gone even then.

**Check again** searches for app leftovers once more. It does not rescan the inventory; that is
what **Rescan** (⌘R) is for.

### Move into quarantine

For a deleted app, the next steps include **Move into quarantine**: settings, caches and app
data go into the quarantine and can be brought back in case the app comes back. Below it, each
individual path is listed with **Show … in Finder**.

> If leftovers are also in `/Library`, moving them needs administrator rights. The app itself
> does not run this action with administrator rights; the sheet then gives the command for
> Terminal ([chapter 5](05-changing-entries.md)).

> **Data in `~/Library/Containers` needs Full Disk Access.** macOS protects other apps' data in
> their containers, even after the app is deleted. Without Full Disk Access for LaunchKeeper,
> macOS refuses the move; since 1.3 the plan says so beforehand, and nothing is moved. The fix: System Settings › Privacy & Security ›
> Full Disk Access → switch LaunchKeeper on (or add it with **+**), restart LaunchKeeper, try
> again. Details in [chapter 5](05-changing-entries.md#app-leftovers-and-full-disk-access).

## Quarantine

Everything LaunchKeeper takes away lands here — **moved, not deleted**. Since 1.2.1 the view is
a list with selection like the others: each row is a quarantine **entry** with a checkbox (for
every entry that still holds files — since 1.12.1), the title — package, the app's bundle ID or entry
—, the kind below it (“App leftovers”, “Package uninstalled”, “Entry removed”), and the state,
the size (since 1.5) and the date on the right.

The **size** (since 1.5) is the space the entry takes up on disk, such as “4 MB” — the most that
**Delete for good** can free. While it is being measured the row shows “…”; empty and restored
entries show no size. “at least 3 MB” means: part of the entry could not be read. That happens
only in the system quarantine, and only as long as the helper does not step in. The introduction
above the list gives the total: “N entries take up” and the space.

The sections follow what an entry holds **right now** — LaunchKeeper checks on disk, not the
manifest's state:

- **Due — older than N days (size)** (since 1.5) — entries that are older than the threshold you
  set and still hold files; they are listed only here. A suggestion, nothing more: LaunchKeeper
  deletes nothing on its own.
- **In the quarantine** — all paths are there.
- **Incomplete — only part arrived** — “N of M paths”; the rest stayed in place.
- **Empty — nothing moved** — attempts where macOS refused the very first step.
- **Restored** — the files are back.

Clicking a row shows the detail column on the right: the title, **Kind**, **State**,
**Created** (since 1.5 with the age, such as “· 104 days old”), **Size** (since 1.5),
**Store** (“your quarantine” or “System quarantine (helper)”), a sentence on what the
state means, for due entries in orange “Older than N days — suggested for deletion. Nothing is
deleted on its own.”, under **Paths** every original path with an icon showing whether it is in the
quarantine, where applicable “Package receipt forgotten — a copy is in the quarantine”, under
**Reasons** the evidence (for app leftovers, for example, why the app counts as deleted), and the
buttons:

- **Restore…** — opens the sheet with the plan, as for every action
  ([chapter 5](05-changing-entries.md)). Restoring never overwrites: if something new is at the
  old location by now, that path is skipped and named. Missing for empty and restored entries.
- **Show in Finder** — opens the entry's folder.
- **Delete for good…** (since 1.2) — opens the sheet with the plan; afterwards there is no way
  back. More on this below.

Right above the list, since 1.13, is the **action bar** — before, these buttons were in the
window's toolbar, far from the rows. With checkboxes set, a second line shows “N selected” with
**Restore (n)**, **Delete for Good (n)** and **Clear selection**; n counts how many of the ticked
entries the action fits. Both only add to the queue. A **right click** on a row offers the same
actions ([chapter 8](08-quarantine-and-undo.md#action-bar-and-right-click)).

In the action bar:

- **Tick all (N)** (since 1.6, ⇧⌘A) — ticks every entry that has a checkbox and is not in the
  queue yet. The right column then offers **Restore from quarantine** and **Delete for good**
  ([chapter 8](08-quarantine-and-undo.md#deleting-several-entries-through-the-queue)).
- **Delete Due Entries… (N)** (since 1.5) — only when something is due. After asking, and
  saying how much space that frees at most, it deletes the due entries for good — with no way back.
  More on this below.
- **Remove empty entries (N)** (since 1.2.1) — only when **your** quarantine has empty entries.
  After asking, it deletes the entries that hold no file, as you and without Touch ID; afterwards
  it says “N empty entries removed.” Empty entries of the system quarantine stay — you delete
  those one at a time.

The toolbar keeps:

- **Reload** — reads the quarantine again and measures the sizes anew, for example after you
  changed something in Terminal.

More in [chapter 8](08-quarantine-and-undo.md#the-quarantine-view).

### Two quarantines

The app and the command line share the quarantine. There are two of them:

| Location | What is kept there |
|---|---|
| `~/Library/Application Support/launchkeeper/quarantine` | what the app took away without administrator rights, and what the command line puts there |
| `/Library/Application Support/launchkeeper/quarantine` | what the helper took away; the folder belongs to root |

The view shows both together. Restoring from the second one runs through the helper and asks
for Touch ID.

> The helper does not restore an entry in **your** quarantine that moved files outside your
> home folder — usually created with the command line: it only puts back what it keeps itself.
> Instead of **Restore…**, the detail column then gives a sentence about it, “Restore in Terminal
> only:” and the command (`launchkeeper quarantine restore … --apply`) with **Copy command**. Its
> checkbox in the list (since 1.12.1) is for **Delete for good** only.

### Deleting for good

Deleting for good is the only real deletion in the app. For a single entry it is **Delete for
good…** in the detail column; due entries can, since 1.5, be deleted in one go after a
confirmation (see below), ticked ones since 1.6 through the queue, which asks once more before
the run
([chapter 8](08-quarantine-and-undo.md#deleting-several-entries-through-the-queue)). The sheet
of a single entry shows the plan first: one step that deletes the entry's
folder, and how many paths go with it. Above the buttons it says in red “Cannot be restored: the
files of this entry are deleted, not moved to the Trash. There is no way back afterwards.” It
runs only with a click on **Delete for good**; Return does not trigger it.

The helper's entries are deleted by the helper, with Touch ID every time. Your own the app
deletes without administrator rights — unless they contain files only root may delete; then the
sheet gives the command for Terminal:

```bash
launchkeeper quarantine purge <name>          # shows the plan only
launchkeeper quarantine purge <name> --apply  # really deletes
```

Which entry goes where is in [chapter 8](08-quarantine-and-undo.md#deleting-for-good), about the
command line in [chapter 10](10-command-line.md).

### Due entries

Since 1.5 LaunchKeeper suggests old entries for deletion. An entry is **due** when it is older
than the threshold you set and still holds files. Due entries are at the very top in the section
**Due — older than N days (size)** and in no other.

> **A suggestion, nothing more.** LaunchKeeper deletes nothing on its own — no matter how old an
> entry is.

**Delete Due Entries… (N)** in the toolbar asks first: “Delete N due entries for good?”, with
“This frees up to X.” and “The files are gone afterwards — there is no way back.” Only a click
on **Delete for good** runs it. The confirmation covers exactly the entries that were due when
you clicked the button; what is no longer due or no longer there when you confirm is skipped.
Your own entries the app deletes itself, without Touch ID; for the entries of the system
quarantine macOS asks **once** for Touch ID or your password — for all of them together.
Afterwards a line below the introduction says what happened, such as “N entries deleted for
good. Up to X freed.”

Not included are entries of your quarantine that only root may delete — they stay listed under
**Due**, but do not count on the button and go one by one in Terminal — and system entries as
long as the helper is not set up or not up to date. The confirmation names both
(“Not included (N): …”).

You set the threshold under Settings › **Quarantine** › **Suggest for deletion**: after 30, 60,
90 (default), 180 or 365 days, or **never**. “never” turns the suggestion off. The setting also
applies to the command line. Details in
[chapter 8](08-quarantine-and-undo.md#deleting-due-entries-in-one-go).

## Watch

Watch reports when something new wants to start automatically or an entry changes — if you
like, even with the window closed. The number after **Watch** in the sidebar counts the new and
changed entries that did not come from LaunchKeeper itself. How to turn it on and what it reports
is in [chapter 7](07-watch.md).

## Queue

In every view, the rows have a checkbox. When you mark some, the **selection box** (“N
selected”) appears at the top of the detail column, with **Add to queue** and the matching
actions; **Clear selection** removes the checkmarks again. **Tick all** (since 1.6, ⇧⌘A) in
the toolbar ticks every row the view shows right now. In the queue you work everything out
with **Check plan** and run it with **Run all** — with a single Touch ID prompt for the whole
run. The number after **Queue** counts the open entries. Everything else is in
[chapter 6](06-the-queue.md).

## History

Since 1.4. The history lists what LaunchKeeper really ran: every action from the app, every one
through the helper, and every one you started in the Terminal with `--apply`. Plans that were
not run are not in it. The history begins with the update to 1.4 — what ran before is only in
the log ([chapter 10](10-command-line.md#what-the-app-and-the-command-line-share)).

The list is grouped by day, the newest on top. Each row shows a symbol for the result, the
action, the target and the time:

| Symbol | Result | Meaning |
|---|---|---|
| green check mark | **done** | ran and was verified afterwards |
| red octagon | **failed** | started, but a step or the verification failed |
| orange hand | **refused** | nothing changed — a gate, the preflight check or you yourself stopped it |

Above the list are three pop-up menus: the **period** (7 days, 30 days, 90 days, 12 months,
Everything — default 30 days), the **action** and the **result**. **Reload** in the toolbar
reads the files again, for example after a run in the Terminal.

The detail column of a row names target, result, time and **Run by** (app, helper or Terminal).
For a failure or a refusal it shows the message and, where LaunchKeeper knows the cause, what
you can do. If the action put something into the quarantine or concerned a quarantine entry,
**Show in Quarantine** leads there; if the entry no longer exists, it says so. **Show in
Inventory** appears as long as the entry is still in the inventory.

A cancelled Touch ID prompt is not a run and is not in the history — nor is an entry you stopped
the queue before. Actions you start in the Terminal as root (`sudo launchkeeper …`) are not
recorded; the command line then says so.

### Where the history is kept and for how long

```
~/Library/Application Support/launchkeeper/history/
```

There is one file per month (`2026-12.jsonl`), one line per action, readable only by you. The
app and the command line write to the same files. The helper does not write into your home
folder; the app records what the helper ran.

**12 months** are kept. Under Settings › **History** › **Keep** you choose 3, 6, 12 or 24 months
or **unlimited**. Older months are deleted as a whole — at once when you change the setting,
otherwise when a new month begins. If a shorter setting would delete months, LaunchKeeper asks
first and names the period. The quarantine and its entries are not affected.

## Next

- [Chapter 4 — Setting up the helper](04-the-helper.md)
