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

/// Carries a value from a detached task to the main actor.
///
/// Used for kit types that are not `Sendable` (`AppLeftoverCandidate`,
/// `SignatureVerification`, a `CommandRunner`). Every carried value is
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

    /// Creates the model.
    /// - Parameter roots: The quarantine directories; default: the user's
    ///   (`~/Library/Application Support/launchkeeper/quarantine`, shared with
    ///   the CLI) and the root-owned system quarantine.
    public init(roots: [String] = [LaunchKeeperPaths.quarantine(home: NSHomeDirectory()), LaunchKeeperPaths.systemQuarantine]) {
        stores = roots.map { QuarantineStore(root: $0) }
    }

    /// Reads the manifests again. Cheap (one JSON file per entry), so it runs on the main actor.
    public func reload() {
        entries = stores.flatMap { $0.list() }.sorted { $0.name > $1.name }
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
        stores.count > 1 && stores[1].load(entry.name) != nil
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

    /// What an entry holds right now.
    /// - Parameter entry: A listed entry.
    /// - Returns: Its holding, by the presence of each quarantined path.
    public func holding(of entry: QuarantineManifest) -> Holding {
        if entry.status == "restored" { return .restored }
        let held = entry.moves.filter { Self.exists($0.quarantined) }.count
        let receipts = entry.receiptCopies.contains(where: Self.exists)
        if held == 0 && !receipts { return .empty }
        return held == entry.moves.count ? .complete : .partial(held: held, of: entry.moves.count)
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
