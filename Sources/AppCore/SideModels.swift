//
//  SideModels.swift
//  AppCore — state of the dedicated views beside the inventory table.
//
//  Each model loads its data off the main thread and exposes plain values
//  for SwiftUI. None of them writes anything: Phase 2 is read-only.
//

import Foundation
import Observation
import LaunchKeeperKit
import HelperShared

/// Carries a value from a detached task to the main actor.
///
/// Used for kit types that are not `Sendable` (`AppLeftoverCandidate`,
/// `SignatureVerification`, a `CommandRunner`, the inventory's `BackgroundItem`s). Every carried value is
/// built once and never mutated afterwards, which makes the unchecked
/// conformance safe.
struct Carry<T>: @unchecked Sendable {
    /// The carried value.
    let value: T
}

// MARK: - App leftovers

/// State of the "App-Reste" view: what apps left behind after they were
/// deleted (CLI V0.8.2, `launchkeeper leftovers`).
///
/// Loaded on demand, not with every scan: the presence check asks
/// LaunchServices and Spotlight for each candidate and takes about 30 s.
@MainActor
@Observable
public final class LeftoversModel {
    /// Every checked bundle id with its verdict (gone, present, unknown, no app evidence).
    public private(set) var candidates: [AppLeftoverCandidate] = []
    /// `true` while a check runs.
    public private(set) var isLoading = false
    /// `true` once a check has finished — the view loads on first appearance only.
    public private(set) var loaded = false
    /// Shows every verdict instead of only "gone" — for checking why an entry is not offered.
    public var showAll = false

    private let load: @Sendable () -> [AppLeftoverCandidate]

    /// Creates the model for the real Mac.
    /// - Parameter sources: Builds the presence sources. The app supplies
    ///   them because LaunchServices and the running apps come from
    ///   `NSWorkspace` — AppKit stays out of AppCore.
    public init(sources: @escaping @Sendable () -> AppPresenceSources) {
        load = { AppLeftoverScanner().scan(sources: sources()) }
    }

    /// Creates the model with a fixed loader (tests, previews).
    /// - Parameter loader: Returns the candidates; called off the main thread.
    public init(loader: @escaping @Sendable () -> [AppLeftoverCandidate]) {
        load = loader
    }

    /// Runs the check again. A call while one runs is ignored.
    public func reload() async {
        guard !isLoading else { return }
        isLoading = true
        let load = self.load
        candidates = await Task.detached(priority: .userInitiated) { Carry(value: load()) }.value.value
        isLoading = false
        loaded = true
    }

    /// What the list shows: only apps that are provably gone, unless `showAll` is on.
    public var visible: [AppLeftoverCandidate] {
        showAll ? candidates : candidates.filter { $0.presence.label == "gone" }
    }

    /// Number of candidates whose app is provably gone.
    public var goneCount: Int { candidates.filter { $0.presence.label == "gone" }.count }
}

// MARK: - Quarantine

/// State of the "Quarantäne" view: what cleanup moved away and can bring
/// back (CLI V0.8, `launchkeeper quarantine list`).
@MainActor
@Observable
public final class QuarantineModel {
    /// The quarantine entries of both stores, newest first.
    public private(set) var entries: [QuarantineManifest] = []
    /// The user's quarantine and the root-owned one (kit 0.12): entries whose
    /// moves need root live under /Library/Application Support/launchkeeper.
    private let stores: [QuarantineStore]
    /// The names in the root-owned store, as of the last `reload()` — asked
    /// per row and per action, so not read from the disk each time.
    private var systemNames: Set<String> = []
    /// The same directories, for the measurement off the main actor.
    private let roots: [String]
    /// What each entry takes up on disk, by name (kit 0.16) — filled by
    /// `measure()`; an entry not measured yet has no value.
    public private(set) var sizes: [String: EntrySize] = [:]
    /// `true` while a measurement runs.
    public private(set) var measuring = false
    /// Entries of the user's own quarantine that hold something only root
    /// may delete (kit `CleanupEngine.userCanDelete`): the app cannot delete
    /// them, only the Terminal can. Found by `measure()`, off the main actor.
    public private(set) var needsTerminal: Set<String> = []
    /// After how many days an entry is suggested for deletion; `0` = never.
    /// Shared with the CLI (`launchkeeper quarantine list --suggest-after-days`).
    public private(set) var suggestAfterDays: Int
    /// Reads the sizes of the root-owned quarantine through the helper —
    /// asked only when the user could not read all of an entry there. Set by
    /// the app; called off the main actor.
    public var systemSizeReader: (@Sendable () -> [String: EntrySize]?)?
    /// The clock — a seam for tests.
    public var now: () -> Date = { Date() }
    private let expiry: QuarantineExpiry
    /// A measurement was asked for while one ran: measure once more after it.
    private var measureAgain = false

    /// Creates the model.
    /// - Parameters:
    ///   - roots: The quarantine directories; default: the user's
    ///     (`~/Library/Application Support/launchkeeper/quarantine`, shared with
    ///     the CLI) and the root-owned system quarantine.
    ///   - expiry: Where the "suggest after N days" setting is kept.
    public init(roots: [String] = [LaunchKeeperPaths.quarantine(home: NSHomeDirectory()), LaunchKeeperPaths.systemQuarantine],
                expiry: QuarantineExpiry = QuarantineExpiry()) {
        self.roots = roots
        stores = roots.map { QuarantineStore(root: $0) }
        self.expiry = expiry
        suggestAfterDays = expiry.suggestAfterDays
    }

    /// Reads the manifests again. Cheap (one JSON file per entry), so it runs on the main actor.
    public func reload() {
        let lists = stores.map { $0.list() }
        entries = lists.flatMap { $0 }.sorted { $0.name > $1.name }
        systemNames = lists.count > 1 ? Set(lists[1].map(\.name)) : []
        suggestAfterDays = expiry.suggestAfterDays
        // A size belongs to an entry that is listed; what is gone takes nothing up.
        let listed = Set(entries.map(\.name))
        sizes = sizes.filter { listed.contains($0.key) }
    }

    /// Measures every entry off the main actor (kit 0.16 `DiskUsage`): a
    /// large uninstalled package is tens of thousands of files.
    ///
    /// The root-owned quarantine is measured as the user first. Only when
    /// that left an entry at "at least" is the helper asked (`systemSizeReader`),
    /// and only its answers for entries of that store are taken.
    public func measure() async {
        // One walk at a time: a second request while one runs only notes that
        // the result will be stale, and the running one goes round again.
        guard !measuring else { measureAgain = true; return }
        measuring = true
        defer { measuring = false }
        repeat {
            measureAgain = false
            let roots = self.roots
            let reader = systemSizeReader
            let result = await Task.detached(priority: .utility) { () -> (sizes: [String: EntrySize], terminal: Set<String>) in
                var sizes: [String: EntrySize] = [:]
                var systemNames = Set<String>()
                var terminal = Set<String>()
                for (index, root) in roots.enumerated() {
                    let store = QuarantineStore(root: root)
                    for entry in store.list() where sizes[entry.name] == nil {
                        sizes[entry.name] = store.size(of: entry.name)
                        if index == 1 {
                            systemNames.insert(entry.name)
                        } else if !CleanupEngine.userCanDelete(store.directory(entry.name), root: root) {
                            terminal.insert(entry.name)
                        }
                    }
                }
                if systemNames.contains(where: { sizes[$0]?.complete == false }), let exact = reader?() {
                    // Only a complete answer replaces a lower bound, and only for the helper's own store.
                    for (name, size) in exact where systemNames.contains(name) && size.complete { sizes[name] = size }
                }
                return (sizes, terminal)
            }.value
            let listed = Set(entries.map(\.name))
            sizes = result.sizes.filter { listed.contains($0.key) }
            needsTerminal = result.terminal.intersection(listed)
        } while measureAgain
    }

    /// What one entry takes up, once measured.
    public func size(of entry: QuarantineManifest) -> EntrySize? { sizes[entry.name] }

    /// What the given entries take up together; `nil` until each is measured.
    public func totalSize(of entries: [QuarantineManifest]) -> EntrySize? {
        var total = EntrySize.zero
        for entry in entries {
            guard let size = sizes[entry.name] else { return nil }
            total = total + size
        }
        return total
    }

    /// `true` when the entry is suggested for deletion: older than the
    /// threshold and still holding files. An empty entry has its own way
    /// out ("Leere Einträge entfernen"), a restored one holds nothing.
    public func isDue(_ entry: QuarantineManifest) -> Bool {
        guard entry.isDue(afterDays: suggestAfterDays, now: now()) else { return false }
        switch holding(of: entry) {
        case .complete, .partial: return true
        case .empty, .restored: return false
        }
    }

    /// The entries suggested for deletion, newest first.
    public var dueEntries: [QuarantineManifest] { entries.filter(isDue) }

    /// The due entries the app can delete in one go: all but those of the
    /// user's own quarantine that only root may delete — those stay a
    /// matter for the Terminal and are named apart.
    public var sweepableEntries: [QuarantineManifest] {
        dueEntries.filter { isSystemEntry($0) || !needsTerminal.contains($0.name) }
    }

    /// Whole days since the entry was made; `nil` when its date cannot be read.
    public func age(of entry: QuarantineManifest) -> Int? { entry.ageInDays(now: now()) }

    /// Saves after how many days an entry is suggested for deletion (`0` = never).
    /// - Returns: `nil`, or why it was not saved.
    @discardableResult
    public func setSuggestAfterDays(_ days: Int) -> String? {
        let failure = expiry.setSuggestAfterDays(days)
        suggestAfterDays = expiry.suggestAfterDays
        return failure
    }

    /// The folder of one entry, for "Reveal in Finder".
    /// - Parameter entry: A listed entry.
    /// - Returns: The entry's directory in whichever store holds it.
    public func directory(of entry: QuarantineManifest) -> String {
        let holder = stores.first { $0.load(entry.name) != nil } ?? stores[0]
        return holder.directory(entry.name)
    }

    /// `true` when the entry sits in the root-owned store (restores go through the helper).
    public func isSystemEntry(_ entry: QuarantineManifest) -> Bool {
        systemNames.contains(entry.name)
    }

    /// What an entry holds right now, read from the disk — the manifest's
    /// status alone says "applied-fail(5)" for an entry that holds nothing
    /// and for one that holds all but one path (TJ 2026-11-01).
    public enum Holding: Equatable, Sendable {
        /// Every moved path is in the quarantine.
        case complete
        /// Some paths are in the quarantine, others never got there.
        case partial(held: Int, of: Int)
        /// Nothing reached the quarantine (macOS refused the first move);
        /// there is nothing to restore and nothing to lose by removing it.
        case empty
        /// Moved back.
        case restored
    }

    /// Whether an entry gets a tick box: it still holds something. Which of
    /// the batch actions takes it is decided per action — deleting for good
    /// fits more entries than restoring (TJ 2026-12-26: entries from outside
    /// the home had no tick box at all, although the app can delete them).
    public func isMarkable(_ entry: QuarantineManifest) -> Bool {
        let holding = holding(of: entry)
        return holding != .restored && holding != .empty
    }

    /// Whether the app can restore a ticked entry: not an entry of the
    /// user's quarantine that moved something outside the home (only root
    /// puts that back, and the helper restores only its own entries).
    public func isRestorableInApp(_ entry: QuarantineManifest) -> Bool {
        guard isMarkable(entry) else { return false }
        return isSystemEntry(entry) || !entry.moves.contains { !$0.original.hasPrefix(NSHomeDirectory() + "/") }
    }

    /// The queue items "restore" gives for a set of entries: every one the
    /// app can put back by a plain move — not an update's entry (it goes
    /// back by a swap, its own button in the detail) and not what only root
    /// restores.
    /// - Parameters:
    ///   - names: Entry names, e.g. the ticked ones.
    ///   - origin: The view's name, stored with each item.
    /// - Returns: One item per fitting entry, sorted by name.
    public func restoreItems(for names: Set<String>, origin: String) -> [QueueItem] {
        actionable(names).filter { $0.kind != "update" && isRestorableInApp($0) }.map {
            QueueItem(target: .quarantine(name: $0.name), title: $0.name, origin: origin, action: .restore(quarantine: $0.name))
        }
    }

    /// The queue items "delete for good" gives for a set of entries: every
    /// one the app can delete — the rest (root-owned files in the user's
    /// quarantine) is the Terminal's.
    ///
    /// Not the only gate: `needsTerminal` is filled by `measure()`, off the
    /// main actor. An entry that slips through before that is refused when
    /// the queue runs — the kit finds out itself that root is needed, and
    /// the app never runs `sudo`.
    /// - Parameters:
    ///   - names: Entry names, e.g. the ticked ones.
    ///   - origin: The view's name, stored with each item.
    /// - Returns: One item per fitting entry, sorted by name.
    public func purgeItems(for names: Set<String>, origin: String) -> [QueueItem] {
        actionable(names).filter { !needsTerminal.contains($0.name) }.map {
            QueueItem(target: .quarantine(name: $0.name), title: $0.name, origin: origin,
                      action: .purge(quarantine: $0.name, system: isSystemEntry($0)))
        }
    }

    /// The named entries that still have a tick box, sorted by name: a tick
    /// outlives its row when the entry was restored meanwhile (review S5).
    private func actionable(_ names: Set<String>) -> [QuarantineManifest] {
        entries.filter { names.contains($0.name) && isMarkable($0) }.sorted { $0.name < $1.name }
    }

    /// What an entry holds right now.
    /// - Parameter entry: A listed entry.
    /// - Returns: Its holding, by the presence of each quarantined path.
    public func holding(of entry: QuarantineManifest) -> Holding {
        // An update's entry that was undone is not empty: the swap put the
        // newer version here. It holds a whole app until it is deleted.
        if entry.status == "restored" && !Self.holdsSwappedVersion(entry) { return .restored }
        let held = entry.moves.filter { Self.exists($0.quarantined) }.count
        let receipts = entry.receiptCopies.contains(where: Self.exists)
        if held == 0 && !receipts { return .empty }
        return held == entry.moves.count ? .complete : .partial(held: held, of: entry.moves.count)
    }

    /// Whether an entry is an update that was undone and still holds the
    /// newer version the swap put into it.
    nonisolated public static func holdsSwappedVersion(_ entry: QuarantineManifest) -> Bool {
        entry.kind == "update" && entry.status == "restored" && entry.moves.contains { exists($0.quarantined) }
    }

    /// `true` for a path that is there — a link counts, it is not followed.
    /// Only "no such file" counts as absent: a path that cannot be read
    /// (permissions, a loop) is treated as there, so an entry is never called
    /// empty on a guess (review 2026-11-01, S2).
    nonisolated public static func exists(_ path: String) -> Bool {
        var info = stat()
        return lstat(path, &info) == 0 || errno != ENOENT
    }

    /// `true` when nothing but directories lies in an entry's folder besides
    /// its manifest — the check right before an entry is removed as empty.
    /// - Parameter directory: The entry's folder.
    nonisolated public static func holdsNoFile(_ directory: String) -> Bool {
        var pending = [directory]
        while let path = pending.popLast() {
            guard let children = try? FileManager.default.contentsOfDirectory(atPath: path) else { return false }
            for child in children {
                let full = path + "/" + child
                if path == directory && child == "manifest.json" { continue }
                var info = stat()
                guard lstat(full, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return false }
                pending.append(full)
            }
        }
        return true
    }

    /// What an entry was about, in words: the package, the app's bundle id,
    /// or the removed item — with the item's kind spelled out.
    ///
    /// A `remove` entry notes the item's stable key first. For a launchd job
    /// that is its label; every other kind carries a prefix (`helper:`,
    /// `startupitem:`, `shell:` …) that reads like a defect in a title
    /// (TJ, 2026-12-12) — it becomes the kind in words.
    /// - Parameter entry: The quarantine entry.
    /// - Returns: The title for lists and the detail column.
    nonisolated public static func title(of entry: QuarantineManifest) -> String {
        if let package = entry.packageIdentifier { return package }
        guard let first = entry.notes.first else { return entry.name }
        return readable(key: first)
    }

    /// A stable key with its kind prefix in words; unknown prefixes and plain
    /// labels come back unchanged.
    /// - Parameter key: The key as the kit writes it (`helper:com.example.tool`).
    nonisolated public static func readable(key: String) -> String {
        guard let colon = key.firstIndex(of: ":") else { return key }
        let rest = String(key[key.index(after: colon)...])
        guard !rest.isEmpty else { return key }
        switch key[..<colon] {
        case "helper": return String(localized: "Hilfsprogramm \(rest)")
        case "startupitem": return String(localized: "Startobjekt \(rest)")
        case "shell": return String(localized: "Shell-Start \(rest)")
        case "plugin": return String(localized: "Erweiterung \(rest)")
        case "cron": return String(localized: "Cron-Eintrag \(rest)")
        case "periodic": return String(localized: "Periodisches Skript \(rest)")
        case "hook": return String(localized: "Anmelde-Hook \(rest)")
        case "legacy": return String(localized: "Anmeldeobjekt \(rest)")
        default: return key
        }
    }

    /// Entries of the user's own quarantine that hold nothing: failed runs
    /// that moved nothing. Only these are removed in one go ("Leere Einträge
    /// entfernen"); the root-owned store's entries stay a single, Touch-ID
    /// decision. A "planned" entry is a run in progress (or one that
    /// crashed): its moves may still come, so it never counts (review B1).
    public var emptyOwnEntries: [QuarantineManifest] {
        entries.filter { !isSystemEntry($0) && $0.status != "planned" && holding(of: $0) == .empty }
    }
}

// MARK: - Quarantine in words

/// Sizes, ages and thresholds of the quarantine as the views word them.
public enum QuarantineText {
    /// "12,4 MB", "mind. 3 MB" for a lower bound, "…" while not measured.
    /// - Parameter size: The entry's size, once known.
    public static func size(_ size: EntrySize?) -> String {
        guard let size else { return "…" }
        let text = ByteCountFormatter.string(fromByteCount: size.bytes, countStyle: .file)
        return size.complete ? text : String(localized: "mind. \(text)")
    }

    /// "heute", "1 Tag alt", "104 Tage alt"; empty without a readable date.
    public static func age(_ days: Int?) -> String {
        guard let days else { return "" }
        switch days {
        case 0: return String(localized: "von heute")
        case 1: return String(localized: "1 Tag alt")
        default: return String(localized: "\(days) Tage alt")
        }
    }

    /// The threshold as a choice: "nach 90 Tagen", "nie".
    public static func threshold(_ days: Int) -> String {
        days == 0 ? String(localized: "nie") : String(localized: "nach \(days) Tagen")
    }
}

// MARK: - Deleting due entries

/// Deletes several quarantine entries for good, in one go — what the
/// Quarantine view runs after the user confirmed "Fällige löschen".
///
/// Entries of the user's own quarantine go through the app's engines, one
/// run each; entries of the root-owned quarantine go to the helper as ONE
/// batch, so macOS asks for Touch ID once. Every deletion is the engine's
/// `quarantine purge` — with its checks, its audit line and its history
/// record — never a file operation of the app's own.
public struct QuarantineSweep: Sendable {
    /// One entry to delete.
    public struct Target: Equatable, Sendable {
        /// The entry's name.
        public var name: String
        /// `true` when it sits in the helper's root-owned quarantine.
        public var system: Bool

        /// Creates a target.
        public init(name: String, system: Bool) {
            self.name = name
            self.system = system
        }
    }

    /// What a sweep did.
    public struct Result: Equatable, Sendable {
        /// The names that are gone.
        public var deleted: [String] = []
        /// What did not work: the entry and the engine's reason.
        public var problems: [Problem] = []
        /// `true` when the user cancelled the authentication — the system
        /// entries were then not touched.
        public var authorizationDenied = false

        /// One entry that stayed.
        public struct Problem: Equatable, Sendable {
            /// The entry's name.
            public var name: String
            /// Why it stayed.
            public var reason: String
            /// What the engine said beyond the reason that the user must
            /// know — above all that a deletion stopped halfway and where
            /// the rest lies (it is no longer listed then).
            public var notes: [String] = []

            /// Creates a problem.
            public init(name: String, reason: String, notes: [String] = []) {
                self.name = name
                self.reason = reason
                self.notes = notes
            }
        }
    }

    private let local: ActionPerforming
    private let privileged: BatchPerforming?

    /// - Parameters:
    ///   - local: Runs purges of the user's own quarantine (the app's engines).
    ///   - privileged: Runs purges of the root-owned quarantine (the helper);
    ///     `nil` leaves those entries with a reason.
    public init(local: ActionPerforming, privileged: BatchPerforming?) {
        self.local = local
        self.privileged = privileged
    }

    /// Deletes the targets. Blocks; call off the main thread.
    /// - Parameter targets: What to delete, each named once.
    /// - Returns: What is gone and what stayed.
    public func run(_ targets: [Target]) -> Result {
        var result = Result()
        func note(_ name: String, _ outcome: ActionOutcome) {
            switch outcome.state {
            case .done: result.deleted.append(name)
            case .failed(let reason), .refused(let reason):
                result.problems.append(.init(name: name, reason: reason,
                                             notes: outcome.messages.filter { $0.hasPrefix("partly deleted") }))
            case .planned: result.problems.append(.init(name: name, reason: "not executed"))
            }
        }
        for target in targets where !target.system {
            note(target.name, local.perform(.purge(quarantine: target.name, system: false), apply: true))
        }
        let system = targets.filter(\.system)
        guard !system.isEmpty else { return result }
        guard let privileged else {
            result.problems += system.map { .init(name: $0.name, reason: String(localized: "Hilfsprogramm nicht verfügbar")) }
            return result
        }
        // One batch, one authentication. The helper's own limit is far above
        // any real quarantine; what exceeds it stays for the next run.
        let batch = Array(system.prefix(PrivilegedBatch.maxRequests))
        let outcomes = privileged.performBatch(batch.map { .purge(quarantine: $0.name, system: true) }, apply: true,
                                               shouldContinue: { true }, progress: { _, _ in })
        for (target, outcome) in zip(batch, outcomes) {
            if outcome.authorizationDenied { result.authorizationDenied = true; continue }
            note(target.name, outcome)
        }
        result.problems += system.dropFirst(batch.count).map {
            .init(name: $0.name, reason: String(localized: "zu viele Einträge für einen Lauf — bitte noch einmal ausführen"))
        }
        return result
    }
}

// MARK: - Signature in depth

/// Signature in depth for one entry, on demand (CLI V0.6.2, `inspect --verify`).
///
/// Not part of the scan: `codesign --verify --strict` and `spctl` cost
/// about a third of a second per path — fine for one entry, too slow for
/// hundreds.
public enum SignatureCheck {
    /// Verifies one file or bundle off the main thread.
    /// - Parameters:
    ///   - path: What to verify — see `target(of:)`.
    ///   - runner: Runs `codesign`/`spctl`; tests inject a stub.
    /// - Returns: Seal, identity, Gatekeeper verdict, authority chain and SHA-256.
    public static func verify(path: String,
                              runner: CommandRunner = SystemCommandRunner()) async -> SignatureVerification {
        let runner = Carry(value: runner)
        return await Task.detached(priority: .userInitiated) {
            Carry(value: SignatureVerifier(runner: runner.value).verify(path: path))
        }.value.value
    }

    /// The path to verify for an entry.
    ///
    /// Extensions, kexts and plug-ins are signed as a whole bundle, so the
    /// bundle path is verified; for everything else the executable.
    /// - Parameter item: The entry.
    /// - Returns: The path, or `nil` when the entry has neither.
    public static func target(of item: BackgroundItem) -> String? {
        let bundleTypes: Set<ItemType> = [.systemExtension, .kernelExtension, .plugin, .appExtension]
        if bundleTypes.contains(item.type), let path = item.path { return path }
        return item.executable ?? item.path
    }
}
