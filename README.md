# LaunchKeeper (app)

The macOS app for [launchkeeper](https://github.com/tietjen/launchkeeper) —
"Autoruns for macOS", visual. Same core (`LaunchKeeperKit`), same guarantees:
a read-only inventory, one gate without bypass, dry-run before every change,
snapshots/quarantine instead of deletion, verification after every write.

**Status: 1.x — overview start page, inventory, actions with the privileged helper, queue, watch, history, built-in help and tour, in-app updates.**

## Documentation

| | English | Deutsch |
|---|---|---|
| Overview | [docs/en/](docs/en/README.md) | [docs/](docs/README.md) |
| User manual (10 chapters) | [manual](docs/en/manual/README.md) | [Handbuch](docs/handbuch/README.md) |
| Feature reference | [features](docs/en/features.md) | [Funktionsreferenz](docs/funktionen.md) |
| How it is built | [architecture](docs/en/architecture.md) | [Architektur](docs/architektur.md) |

## Installation (macOS 14+)

```
brew install --cask tietjen/tap/launchkeeper-app
```

Or by hand: download `LaunchKeeper-<version>.dmg` from the
[releases](https://github.com/tietjen/launchkeeper-app/releases), open it and
drag LaunchKeeper into Applications. The app is universal (Apple silicon +
Intel), signed with a Developer ID and notarized; the DMG carries a stapled
ticket, so Gatekeeper accepts it offline too. Keep the app in /Applications —
launchd starts its privileged helper from inside the bundle.

Updates arrive in the app (LaunchKeeper › Nach Updates suchen …, or
automatically): Sparkle installs only DMGs signed with the project's EdDSA
key. The helper comes with the update and restarts in the new version.

## Build

```bash
Scripts/build-app.sh                                   # → dist/LaunchKeeper.app (Developer ID signed)
LAUNCHKEEPER_KIT_PATH=../launchkeeper Scripts/build-app.sh   # against a local launchkeeper checkout
swift test                                             # AppCore tests
```

### Localization

German and English. Keys are the German source text; translations live in
`Localization/Localizable.xcstrings` (open it in Xcode, or edit the JSON).
After changing UI text run `Scripts/localize.sh` — it collects every
localizable string through the compiler, adds new ones (English marked
"new") and drops unused ones; `Scripts/localize.sh --check` (CI) fails while a
string lacks its translation. `build-app.sh` compiles the catalog into the
bundle's `de.lproj`/`en.lproj`; other system languages fall back to English.

### Cutting a release (maintainer)

Bump `VERSION`, add a `## [x.y.z]` section to `CHANGELOG.md`, commit, then push
the tag `vx.y.z` to GitHub: `.github/workflows/release.yml` runs
`Scripts/release.sh` (universal build, notarize + staple app and DMG, Sparkle
signature, `appcast.xml`) and publishes the release — the in-app feed is
`releases/latest/download/appcast.xml`. Rehearse locally without Apple:
`Scripts/release.sh x.y.z --no-notarize` (needs `rbw` unlocked for the
Sparkle key).

Requirements: macOS 14+, Swift 6 (Xcode 16+).

## Architecture

- `AppCore` — UI-free logic on top of `LaunchKeeperKit` (loading, filtering, counting, the
  overview's tiles and “new since last look”); tested.
- `LaunchKeeperGUI` — the SwiftUI app (installed as `LaunchKeeper.app`): overview (the start
  page), sidebar, table, detail, queue.
- `HelperShared` / `HelperCore` / `LaunchKeeperHelper` — the privileged helper
  (Phase 5): an SMAppService daemon inside the app bundle, reached over XPC with
  code-signing requirements on both sides (team-signed app ↔ team-signed
  helper). It never runs commands it is sent — only "operation + entry key /
  quarantine name / package id" — and resolves, gates, plans and verifies with
  the same engines as the CLI, as root. Every execution needs LaunchKeeper's
  own authorization right (`de.paranoidsecurity.LaunchKeeper.modify`: admin,
  not shared, no grace period → Touch ID or password each time). The app sends
  an empty authorization; the helper requests the right on it with interaction
  allowed, so macOS asks in the user's session right before the action. The
  app never sends requests to a helper of another version and offers a restart. `sudo` steps of a plan run
  directly, but only for an allowlist of tools at fixed paths. Audit lines go
  to `/Library/Logs/launchkeeper/operations.log`. Root keeps
  nothing in the user's home: the helper's quarantine, backups and config
  snapshots live in `/Library/Application Support/launchkeeper` (only root
  can write it; created and chain-checked before every request). It removes
  and snapshots only in the system launch directories, and restores only its
  own entries after checking ownership and meaning; entries of the user's
  quarantine (CLI) are restored in Terminal (helper 0.1.8).
- Set up once: LaunchKeeper › Settings (⌘,) › Einrichten, then allow it in
  System Settings › General › Login Items & Extensions. Keep the app in
  /Applications — launchd starts the helper from inside the bundle.
- Watch (Phase 7): the CLI's `InventoryWatcher` inside the app. Every scan of
  the app (launch, ⌘R, after an action, FSEvents on autostart locations, a full
  check every ten minutes) is compared with the last complete one; incomplete
  scans are never compared. New or changed entries become macOS notifications
  (a click selects the entry); changes LaunchKeeper made itself are listed as
  its own, never notified. Events go to `~/Library/Logs/launchkeeper/watch.log`,
  the same JSON lines as `launchkeeper watch`. While on, an eye in the menu bar;
  optional launch at login (`SMAppService.mainApp`).
- Taking away a working entry (kit 0.10, `remove --working`): offered after
  "Deaktivieren" as "In die Quarantäne verschieben" — disabled, then its plist
  moved into the quarantine (restorable in the app), never deleted.
- Overview (1.6): the window opens on a start page. “Zu tun” shows a tile only when something
  is behind it (new entries, orphans, queue items with a problem or open, due quarantine
  entries, app leftovers, the helper); a click opens the list behind the number. “Zustand”
  always shows inventory, quarantine, watch, helper and Full Disk Access. “Neu seit letztem
  Blick” compares each scan with the entries already seen
  (`~/Library/Application Support/de.paranoidsecurity.LaunchKeeper/seen.json`, keys only,
  0600) until “Als gesehen markieren”.
- Batches (1.6): “Alle ankreuzen” (⇧⌘A) ticks every row a view shows; ticked quarantine entries
  can be deleted for good through the queue, which names them and asks before the run.
- Apps (1.7, kit 0.17): every app from `/Applications` and `~/Applications` with what starts
  on its behalf and what on disk belongs to it, in the levels certain, likely and unclear.
  Read-only; user data is marked and never suggested for removal, and the user's own folders
  (Documents, Desktop, Downloads, …) never appear.
- App ledger in the background (1.8, kit 0.18): an optional per-user service (`LaunchKeeperAgent`,
  `SMAppService.agent`, off by default) keeps one record per app up to date while the app is
  closed — what belongs to it, since when, and what a deleted app left behind. No privileges, no
  interface; it writes only `~/Library/Application Support/launchkeeper/ledger`.
- Watch while the app is closed (1.9, kit 0.19): the same service can watch the autostart
  locations (opt-in). Its reference inventory is kept on disk, so changes made while logged out
  are reported at the next login. No Background Task Management (it would ask for Touch ID), no
  signature checks; it steps back while the app's own watch runs.
- Coming: Sparkle updates.

## Conventions

- **Comments to industry best practice:** DocC `///` on every type, property,
  initializer and function (summary line, then `- Parameters:` /
  `- Returns:` / `- Throws:` where they apply); inline `//` comments say *why*
  — constraints, safety rules, lessons from live runs — never what the code
  plainly does. A file header names what the file is for.
- UI text is German by default (`defaultLocalization: "de"`), English follows.
- Swift 6 strict concurrency; scans and checks never run on the main thread.

MIT License.
