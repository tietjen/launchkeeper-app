# Quarantine and ways back

*Deutsch: [Quarantäne und Rückwege](../../handbuch/08-quarantaene-und-rueckwege.md)*

LaunchKeeper almost never deletes. What gets taken away during a cleanup — a package, the leftovers
of a deleted app, a service you want to get rid of — is **moved**, not deleted: into the
**quarantine**. From there it can be brought back. This chapter explains where the quarantine is,
how you restore something, and which other ways back there are.

## What the quarantine is

Every action that takes something away creates an **entry** in the quarantine: a folder with

- `manifest.json` — what was moved, from where, when, and with what result; written before the
  first file moves,
- `files/` — the files themselves, under their **original path**:
  `/Library/LaunchDaemons/com.example.plist` becomes `files/Library/LaunchDaemons/com.example.plist`,
- for packages, `receipt/` — a copy of the package receipt, in case it was forgotten.

Moving usually means renaming on the same volume: then it is instant, needs no extra space, and
owner and permissions stay as they were. If a file is on a different volume than the quarantine,
`mv` copies it over and then removes the original.

## Two stores

There are two quarantines, depending on who took something away:

| Store | Location | Who writes there |
|---|---|---|
| **yours** | `~/Library/Application Support/launchkeeper/quarantine` | the app for actions without administrator rights (for example app leftovers in `~/Library`) and the `launchkeeper` command line |
| **the system's** | `/Library/Application Support/launchkeeper/quarantine` | **root only** — the helper for everything that needs administrator rights (package uninstalls, services in `/Library`), and the command line via `sudo` (`quarantine restore/purge --apply`) |

Next to the system quarantine are two more folders of the helper:

```
/Library/Application Support/launchkeeper/
├── quarantine/         what the helper took away
├── backups/            backups of the launch folders before removal
└── config-snapshots/   copies of configuration files before a change
```

This tree belongs to root, and nobody else may write into it. That is intentional: if the helper
worked with administrator rights in your home folder, any program running under your name could
rename a folder or slip in a link between the check and the write — and so get the helper to
overwrite system files. More on this in
[chapter 9](09-security-and-privacy.md#one-tree-only-root-writes).

The app and the command line **both see both stores**; the **Quarantine** view shows all entries
together, newest at the top.

## The Quarantine view

In the sidebar under **Views › Quarantine**. Since 1.2.1 it is a list with selection like the
other views: clicking a row shows everything about that entry in the detail column on the right;
there is nothing to expand any more.

Each row shows

- a **checkbox** — for every entry that still holds files (not for empty or restored ones).
  Since 1.12.1 also for entries that only go back in Terminal: the app can delete them, just not
  restore them — **Restore from quarantine** therefore leaves them out,
- the **title**: the package, the app's bundle ID or the entry (since 1.2.2 with the kind in
  words, such as “Helper tool com.example.tool” instead of `helper:com.example.tool`), with the **kind** below in small
  print: “App leftovers”, “Package uninstalled” or “Entry removed”,
- on the right, the **state**, the **size** (since 1.5) and the **date**.

### The size

Since 1.5 the view shows what each entry takes up on disk:

- in every row between the state and the date, such as “4 MB”. While it is being measured the row
  shows “…”; empty and restored entries show no size;
- in the introduction above the list, the total: “N entries take up” (or “1 entry takes up”) and
  the space;
- in the detail column in the **Size** line.

This is the space allocated on disk for the entry's **whole folder** — moved files, copies of
package receipts and the manifest. It is the most that **Delete for good** can free: files that
share blocks are counted in full.

**“at least 3 MB”** is a lower bound: part of the entry could not be read. That happens only in
the system quarantine, because a file keeps its owner and permissions in the quarantine — what
only root could read before, only root can read there. For these entries the app asks the helper
for the exact size ([chapter 4](04-the-helper.md#measuring-the-size-of-the-quarantine-without-touch-id)).
If it is not set up or outdated, the lower bound stays.

Sizes are measured in the background: each time the list changes, when an entry's state changes
(for example after a restore), after a queue run and on **Reload**. The measurement never follows
links. The helper spends at most 30 seconds on one measurement of its quarantine; what it does
not reach in that time stays “at least”. If its answer is itself only a lower bound, it does not
replace the app's own count.

### Grouped by what is really there

The sections follow what an entry holds **right now** — LaunchKeeper checks on disk whether each
moved path is in the quarantine, rather than relying on the state in `manifest.json` (which says
`applied-fail(5)`, for example, both for an entry that holds nothing and for one that lacks only
one path):

| Section | State in the row | Meaning |
|---|---|---|
| **Due — older than N days (size)** (since 1.5) | as elsewhere: “in the quarantine” or “N of M paths” | older than the threshold you set and still holding files — **suggested** for deletion, see [below](#due--a-suggestion-nothing-more) |
| **In the quarantine** | “in the quarantine” (green) | all paths are there and can be restored |
| **Incomplete — only part arrived** | “N of M paths” (orange) | part of it arrived, the rest stayed in place — usually because macOS refused the move ([Full Disk Access](05-changing-entries.md#app-leftovers-and-full-disk-access)) |
| **Empty — nothing moved** | “empty” | attempts where macOS refused the very first step; they hold no files |
| **Restored** | “restored” | the files are back; the entry is only the record of it now |

Empty sections are left out. Within a section the newest entries are at the top.

### Due — a suggestion, nothing more

Since 1.5 an entry that is older than a threshold and still holds files is listed in a section of
its own at the very top: **Due — older than N days (size)** — in parentheses, what these entries
take up together. A due entry is listed only there, in no other section. Below the section it
says: “A suggestion, nothing more: LaunchKeeper deletes nothing on its own. …” — and, when due
entries are among them that only root may delete, how many there are
([below](#what-is-not-included)).

> **Nothing is ever deleted on its own because of its age.** “Due” only means: LaunchKeeper
> suggests that you delete the entry. Whether and when is up to you.

These do not become due:

- entries still marked as a run in progress (state `planned` in the manifest),
- restored entries,
- empty entries — for those there is **Remove empty entries**,
- entries whose date cannot be read.

You set the threshold in Settings (**⌘,**) in the **Quarantine** section, with the pop-up menu
**Suggest for deletion**: “after 30 days”, “after 60 days”, “after 90 days” (default),
“after 180 days”, “after 365 days” or “never”. “never” turns the suggestion off — then there is
neither the section nor the **Delete Due Entries…** button. The app shares the setting with the
command line (`launchkeeper quarantine list --suggest-after-days N`, 0 = never, see
[chapter 10](10-command-line.md#the-quarantine)); it is stored in
`~/Library/Application Support/launchkeeper/quarantine-settings.json`.

How to delete due entries is described
[below](#deleting-due-entries-in-one-go).

### The detail column

For the selected entry, the right-hand side shows:

- the title, **Kind**, **State**, **Created** (date and time, since 1.5 with the age:
  “· 104 days old”), **Size** (since 1.5, see [above](#the-size)) and **Store** — “your quarantine”
  or “System quarantine (helper)”, see [above](#two-stores) —, with a sentence below on what the
  state means;
- for a due entry (since 1.5) in orange: “Older than N days — suggested for deletion. Nothing is
  deleted on its own.”;
- **Paths**: every original path, with an icon in front showing whether it is in the quarantine
  or not; for packages also “Package receipt forgotten — a copy is in the quarantine”;
- **Reasons**: the evidence that led to the action — for app leftovers, for example, why the app
  counts as deleted;
- the buttons:
  - **Restore…** opens the sheet with the plan — as with every action
    ([chapter 5](05-changing-entries.md)). Only a second click runs it. Empty and restored
    entries have no such button; for entries that only go back in Terminal, the command with
    **Copy command** takes its place ([below](#who-restores-what)).
  - **Show in Finder** opens the entry's folder.
  - **Delete for good…** (since 1.2) deletes the entry with no way back — only after the plan,
    see [below](#deleting-for-good).

### Action bar and right click

Since 1.13 the view's actions are **right above the list** instead of in the window's toolbar;
only **Reload** stays there.

With checkboxes set, a second line appears: “N selected”, **Restore (n)**, **Delete for Good
(n)** and **Clear selection**. n counts how many of the ticked entries the action fits — Restore
leaves out what only goes back in Terminal, and updates; Delete for Good leaves out what only
root may delete. Both buttons put the entries into the **queue**; nothing runs before you start
it there, and before deleting it asks once more. The checkmarks of the queued entries go, those
of the others stay for the next action. In the queue, the action of a quarantine entry can no
longer be switched since 1.13 — take it out and add it again. Afterwards the bar says “N added to the queue”
with **Open queue**. The right column offers the same as before under **Add to queue**.

A **right click** on a row opens the same actions at the pointer:

- **Tick** or **Untick**,
- **Restore — Add to Queue** and **Delete for Good — Add to Queue**. On a **ticked** row they
  stand for all ticked entries (as in the Finder), and the menu names the count; on any other
  row for that entry alone,
- **Take out of the queue** when the entry is already there,
- **Show in Finder** and **Tick all (N)**.

What does not fit an entry is grayed out. The buttons of the first line:

- **Tick all (N)** (since 1.6, ⇧⌘A) ticks every entry that has a checkbox and is not in the
  queue yet; N counts how many those still are. Nothing runs
  ([chapter 6](06-the-queue.md#tick-all)).
- **Delete Due Entries… (N)** (since 1.5) appears only when something is due; N is the number of
  due entries that can be deleted this way — those only root may delete do not count. While the queue is running, the button is disabled. It asks first and then deletes
  all due entries for good — see
  [Deleting due entries in one go](#deleting-due-entries-in-one-go).
- **Remove empty entries (N)** (since 1.2.1) appears only when **your** quarantine has empty
  entries. After asking (“Remove N empty entries?”) it deletes exactly the entries that hold no
  file — failed attempts — as you, without Touch ID. Entries with files stay; nothing that could
  be restored is lost. Afterwards the line “N empty entries removed.” appears below the
  introduction. Empty entries of **the system's** store are not cleared with it — they stay a
  decision per entry with **Delete for good…** and Touch ID.
- **Reload** reads the quarantine again and measures the sizes anew, for example after you
  changed something in Terminal.

Since LaunchKeeperKit 0.13.1 no new empty entries appear: if a run moves nothing, the core keeps
no entry either. Before, every retry added an empty entry with the state `applied-fail`;
**Remove empty entries** clears those old ones away.

Several entries at once: set the checkboxes — one by one or with **Tick all** —, on the right
choose **Restore from quarantine** or, since 1.6, **Delete for good**, then run it in the
[queue](06-the-queue.md) — system entries with a single Touch ID prompt. For deleting see
[below](#deleting-several-entries-through-the-queue).

### Who restores what

| Entry | Restore |
|---|---|
| in **your** store, all paths in your home folder | the app itself, without administrator rights |
| in **the system's** store | the helper, after Touch ID or password |
| in **your** store, but with paths outside your home folder | **Terminal only** |

The last row concerns entries from the command line and from versions before kit 0.12 — a package
you uninstalled in Terminal, say, or a removed helper tool from `/Library/PrivilegedHelperTools`.
They are in your store, but putting them back needs administrator rights. The helper only restores
entries it created itself. The checkbox of such entries (since 1.12.1) is for **Delete for good** only. Instead of
**Restore…**, the detail column shows (since 1.2.2 with a sentence saying why) “Restore in
Terminal only:”, the command with `--apply` below it, and the **Copy command** button. Without
`--apply` the command line shows the plan first:

```bash
launchkeeper quarantine restore 2026-09-27-101500Z-uninstall-com.example.tool    # the plan first
launchkeeper quarantine restore 2026-09-27-101500Z-uninstall-com.example.tool --apply
```

For the steps that need root, `launchkeeper` asks for your password via `sudo`.

### What the helper refuses

Even for entries in its own store, the helper checks right before putting them back whether it can
trust the entry. It refuses if

- an original path is **in your home folder** — root does not write there,
- an original path is **where users can write**: `/Users/`, the temporary folders, `/Volumes/`,
  `/opt/homebrew/`, or under a folder that a user without administrator rights can change,
- a path is under `/System` or is not a clean absolute path,
- something in the entry does not belong to root, contains a link (symlink), or a path does not
  match its origin.

In the first two cases, the reason names the way that still works: `launchkeeper quarantine
restore <name>` in Terminal.

> **Restoring never overwrites.** If something new is at the original location in the meantime,
> that path is skipped and named in the result.

## Deleting for good

Deleting a quarantine entry for good is the only real deletion in LaunchKeeper. Afterwards there
is no way back. That is why it happens only explicitly — in the app or in Terminal. The app has
three ways:

- for a single entry with **Delete for good…** ([below](#in-the-app)),
- for all [due](#due--a-suggestion-nothing-more) entries, after a confirmation,
  [in one go](#deleting-due-entries-in-one-go) (since 1.5),
- for ticked entries [through the queue](#deleting-several-entries-through-the-queue)
  (since 1.6), which asks once more before the run.

### In the app

Since 1.2 the **Quarantine** view has **Delete for good…** — since 1.2.1 in the detail column of
the selected entry. The button opens the usual sheet:

- **The plan first.** A single step, `rm -rf -- <entry folder>` — “delete the quarantine entry
  for good — NOT restorable” (the core's messages stay in English); plus the core's note on how
  many paths would be deleted, and a warning if the entry was not created completely.
- **A red notice** above the buttons: “Cannot be restored: the files of this entry are deleted,
  not moved to the Trash. There is no way back afterwards.”
- **Delete for good** runs it — “Delete for good (Touch ID)” when it goes through the helper.
  Return does not trigger this button; it takes a deliberate click.

Restored entries can be deleted this way too; then whatever is left of them goes. Several
entries at once go, since 1.6, through checkboxes and the queue
([below](#deleting-several-entries-through-the-queue)); up to 1.5 there were neither checkboxes
nor a place in the queue for it.

### Who deletes what

| Entry | Delete for good |
|---|---|
| in **the system's** store | the helper, after Touch ID or password — every time (with **Delete Due Entries…** and in the queue once for all) |
| in **your** store, yours through and through | the app itself, without administrator rights and without Touch ID |
| in **your** store, with files only root may delete | **Terminal only** |

- **The system's store:** everything the app did with administrator rights. Before the helper
  deletes, it checks that the entry is one of its own — it belongs to root and was
  writable for nobody else.
- **Yours through and through** means: every folder in the entry belongs to you and is writable
  for you, and no file is locked or immutable. That is the typical case for app leftovers.
- **With files only root may delete** — for example a package you uninstalled with the command
  line via `sudo`: the sheet shows the plan but cannot run it. Under “Needs administrator rights”
  it explains that the helper only deletes entries it made itself, and gives the command
  `launchkeeper quarantine purge <name> --apply` with **Copy**; in Terminal, macOS asks for your
  password (unlock locked files first with `chflags -R nouchg`). It is the same rule as for
  [restoring](#who-restores-what) such entries.

### Deleting due entries in one go

Since 1.5 the toolbar has **Delete Due Entries… (N)** as soon as something is
[due](#due--a-suggestion-nothing-more). The button does not delete right away, it asks:

- **“Delete N due entries for good?”** (for a single one “Delete 1 due entry for good?”), and
  below it whatever applies:
  - “This frees up to X.” — left out while the sizes are not measured yet;
  - “The files are gone afterwards — there is no way back.”;
  - “For the system’s quarantine (N), macOS asks once for Touch ID or your password.”;
  - “Not included (N): entries in the system’s quarantine — the helper is not set up or not up
    to date.”;
  - “Not included (N): entries only root may delete — those go one by one in Terminal.”
- Only **Delete for good** runs it.

**“Up to”**, because the size is the space allocated: if files share blocks, less is freed than
it says.

**The confirmation covers exactly the entries that were due when you clicked the button.** If the
list, the threshold or the date changes while it is open, nothing is deleted that was not part of
it. What is no longer due or no longer there when you confirm is skipped — the set can only
shrink.

After that, each entry gets the same treatment as with **Delete for good…** on a single entry —
with the same checks, a line in the log and a record in the
[History](03-the-views.md#history) per entry:

| Entry | Who deletes |
|---|---|
| in **your** store, yours through and through | the app itself, one after the other, without Touch ID |
| in **the system's** store | the helper, all of them as **one** batch — a single prompt for Touch ID or password with the text “LaunchKeeper wants to delete N quarantine entries for good.” |
| in **your** store, with files only root may delete | **not included** — one by one in Terminal |

#### What is not included

- **Entries of your store that only root may delete.** They stay listed under **Due**, but are
  not part of deleting in one go and do not count in the number on the button. Below the section
  it then says: “N of them can only be deleted by root: those go one by one in Terminal —
  “Delete for good…” in the detail column gives the command.” LaunchKeeper knows this only once
  the sizes have been measured. The way is the one described [above](#who-deletes-what).
- **System entries without a usable helper.** If the helper is not set up, or outdated after an
  update and not restarted yet ([chapter 4](04-the-helper.md#versions-and-updates)), LaunchKeeper
  does not try these entries at all; the confirmation says so (“Not included …”). If **only**
  system entries are due, no confirmation opens; a line below the introduction then says: “The
  due entries are in the system’s quarantine. For those the helper must be set up and up to date
  (Settings › Helper).”

#### The result

Afterwards a line below the introduction says what happened:

- “N entries deleted for good. Up to X freed.” (or “1 entry deleted for good. …”) — everything
  went through;
- “N of M entries deleted for good.” — part of it stayed. Below it, **every** entry that stayed
  is listed with the core's reason. If a deletion stopped halfway, the core's note on where the
  rest lies is shown too — that rest is no longer listed in the view;
- “N were no longer due or no longer there in the meantime and were kept.” — part was skipped;
  if that was all of them: “Nothing deleted — the entries are no longer due or no longer there.”;
- “The authentication was cancelled — the system’s entries were kept.” — you cancelled the macOS
  prompt.

The command line has no bulk delete: `launchkeeper quarantine list --due` shows the due entries,
and they are deleted there one by one.

### Deleting several entries through the queue

Since 1.6 ticked entries can be deleted together — not only the due ones:

1. **Set the checkboxes**, one by one or with **Tick all (N)** (⇧⌘A) in the action bar above the list. The same
   entries as before have a checkbox: not the empty ones, not the restored ones and not those
   that only go back in Terminal.
2. In the right column, under **Add to queue**, choose **Delete for good** — the button is next
   to **Restore from quarantine**. The counter (“n of m”) shows how many of the ticked entries
   are included: entries only the Terminal can delete stay out ([above](#who-deletes-what)).
   Only what can still have a checkbox counts — an entry restored meanwhile drops out. Below it
   says: “Deleting for good has no way back. The queue asks once more before it runs.”
3. In the [queue](06-the-queue.md), **Check plan** and **Run all**. Before a run that contains
   such items it asks once more — “Several items delete for good” or “1 item deletes for good”
   — and lists the entries by name (up to eight, then “and N more”). Only **Run all** in this
   confirmation starts the run. Return on **Run all** therefore never deletes unasked, and
   exactly what you confirmed is deleted: an item that was not confirmed is refused (“not
   confirmed — deleting for good only runs after your confirmation”)
   ([chapter 6](06-the-queue.md#confirmation-before-deleting-for-good)).

Who deletes is the same as for a single entry: entries of the system's store are deleted by the
helper — with **one** Touch ID prompt for the whole run, as usual in the queue —, your own by
the app itself. For each entry it is the same checked deletion as with **Delete for good…**.

**And “Delete Due Entries…”?** It stays as it is: it deletes only the due entries, directly
from the view, after its own confirmation. With checkboxes and the queue you choose yourself
which entries go — whatever their age — and do the deleting together with other items in one
run.

### In Terminal

```bash
launchkeeper quarantine list                     # what is in there, with names, size and age
launchkeeper quarantine list --due               # only the due entries (since kit 0.16)
launchkeeper quarantine purge <name>             # only the plan, nothing is deleted
launchkeeper quarantine purge <name> --apply     # delete permanently — NOT restorable
```

- **Without `--apply`, nothing happens.** The plan states how many paths would be deleted, and
  warns if the entry was not created completely — then check `quarantine restore` first.
- Exactly this one folder is deleted; before that, `launchkeeper` checks that it lies directly
  inside one of the two quarantines. An entry of your store that is yours through and through it
  deletes without `sudo` (since LaunchKeeperKit 0.13); otherwise with `sudo rm -rf`, and Terminal
  asks for your password.
- Afterwards, `launchkeeper` checks that the folder is really gone.

## Other ways back

Not everything goes through the quarantine. Every action names its way back already in the plan
and in the result (the **Way back** line).

### Disable ↔ Enable again

**Disable** only changes a state, not a file. The way back is **Enable again** on the same entry —
in the detail column or in the queue. Disabled entries stay visible in the inventory.

### Backups of the launch folders

**Remove** of an orphaned launch file is the one action that deletes a file. Before that,
LaunchKeeper backs up the launch folders — no backup, no deletion:

| Who | Where to |
|---|---|
| App without administrator rights, command line | `~/Library/Application Support/launchkeeper/backups` |
| Helper | `/Library/Application Support/launchkeeper/backups` |

The way back in the result names the backup. Putting it back happens in Terminal; the command finds
backups in both locations:

```bash
launchkeeper restore <backup>                 # plan
launchkeeper restore <backup> --apply         # copy back
launchkeeper enable <label> --now --apply     # and load again
```

### Copies of configuration files

Before LaunchKeeper changes a configuration file — your crontab, the login window settings —, it
stores a copy: in your home folder under
`~/Library/Application Support/launchkeeper/config-snapshots`, for the helper under
`/Library/Application Support/launchkeeper/config-snapshots`. The way back in the plan names the
command that restores the old state from this copy.

### Ways back in the queue

After a queue run, **Add ways back** creates new entries with the way back for everything that was
done in this session: **Disable** ↔ **Enable again**, and **Restore from quarantine** for everything
that went into the quarantine. There is no entry there for deleted orphaned launch files — their
way back is the backup above. What was deleted for good through the queue (since 1.6) has no
way back. Details in [chapter 6](06-the-queue.md#cleaning-up-and-ways-back).

## Next

- [Chapter 9 — Security and privacy](09-security-and-privacy.md)
