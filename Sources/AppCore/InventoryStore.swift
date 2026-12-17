//
//  InventoryStore.swift
//  AppCore — UI-free state of the inventory window.
//
//  The store owns the result of the last scan and answers everything the
//  sidebar and the table ask: which rows are visible, how many entries a
//  sidebar item has, which categories exist at all. It holds no SwiftUI
//  types, so it is tested with plain XCTest.
//

import Foundation
import Observation
import LaunchKeeperKit

// MARK: - Row

/// One row of the inventory table, wrapping one `BackgroundItem`.
///
/// The identity is the item's **stable entry key** (`BackgroundItem.key`).
/// The CLI's display ids ("01", "02" …) are positional per scan and would
/// point at a different entry after the next rescan, so the app never uses them.
public struct InventoryRow: Identifiable {
    /// The stable entry key — survives rescans, used for selection.
    public var id: String { item.key }

    /// The scanned entry this row shows.
    public let item: BackgroundItem

    /// Creates a row for one scanned entry.
    /// - Parameter item: The entry as the scan returned it.
    public init(item: BackgroundItem) { self.item = item }

    // Sortable column values. `Table` sorts through key paths, so each
    // column needs a plain, comparable property rather than a formatter.

    /// Display name of the entry.
    public var name: String { item.displayName }
    /// The entry's category in the user's language (`ItemCategory.localizedTitle`).
    public var category: String { item.category.localizedTitle }
    /// The entry type in the tool's vocabulary ("user-agent", "cron-job" …).
    public var kind: String { item.type.rawValue }
    /// Provenance kind ("receipt", "manual", "apple" …), "unknown" when none was resolved.
    public var origin: String { item.provenance?.kind.rawValue ?? "unknown" }
    /// Code-signature status as the scan recorded it, or an en dash.
    public var signature: String { item.codeSignatureStatus ?? "–" }
    /// The backing file, else the executable, else an en dash.
    public var path: String { item.path ?? item.executable ?? "–" }
    /// `true` for Apple's own entries, which the "hide Apple" toggle removes.
    public var isAppleInternal: Bool { ListFilter.isAppleInternal(item) }

    /// Status badges for the table's colour codes, most important first.
    ///
    /// A BTM leftover is reported instead of "orphan": both flags are set on
    /// such an entry, but "leftover" is the more precise statement (the
    /// source is already gone, only a record remains).
    public var badges: [Badge] {
        var out: [Badge] = []
        if item.metadata["btm-leftover"] == "true" { out.append(.leftover) }
        else if item.orphaned { out.append(.orphan) }
        if item.codeSignatureStatus?.contains("unsigned") == true || item.codeSignatureStatus?.contains("not signed") == true {
            out.append(.unsigned)
        }
        if !item.riskFlags.isEmpty { out.append(.review) }
        if !item.enabled { out.append(.disabled) }
        if item.running { out.append(.running) }
        return out
    }

    /// The status markers a row can carry.
    public enum Badge: String, Sendable, CaseIterable {
        /// The entry's source is provably gone.
        case orphan
        /// Only a Background Task Management record is left.
        case leftover
        /// The executable carries no code signature.
        case unsigned
        /// A review hint (temp path, shell interpreter as a service …) — never a malware verdict.
        case review
        /// Switched off (launchd override, pluginkit election, commented cron line …).
        case disabled
        /// A process is running for it right now.
        case running
    }
}

// MARK: - Sidebar

/// What the sidebar selects: a slice of the inventory table or one of the
/// dedicated views beside it.
public enum SidebarSelection: Hashable, Sendable {
    /// The start page: what there is to do, in tiles (v2 Phase 4).
    case overview
    /// Every entry.
    case all
    /// Entries that were not there when the user last marked the inventory as seen.
    case recent
    /// Entries whose source is provably gone.
    case orphans
    /// One Autoruns-style category.
    case category(ItemCategory)
    /// System Settings › Login Items & Extensions, rebuilt from the inventory.
    case background
    /// Installer packages (receipts) behind the inventory.
    case receipts
    /// What gone apps left behind.
    case leftovers
    /// The installed apps: what starts on their behalf and what belongs to them (kit 0.17).
    case apps
    /// What cleanup moved away and can bring back.
    case quarantine
    /// What the watch noticed since it was switched on (Phase 7).
    case watch
    /// The work queue (Phase 10).
    case queue
    /// What was really executed — app, helper and CLI (v2 Phase 2).
    case history

    /// `true` when the selection filters the inventory table; `false` for a dedicated view.
    public var isInventory: Bool {
        switch self {
        case .all, .recent, .orphans, .category: return true
        case .overview, .background, .receipts, .leftovers, .apps, .quarantine, .watch, .queue, .history: return false
        }
    }
}

// MARK: - Scan reasons

/// Why a scan runs. The watch (Phase 7) compares every scan with the one
/// before; the reason decides whether a difference was caused by
/// LaunchKeeper itself and how the event is labelled.
public enum ScanReason: Equatable, Sendable {
    /// The first scan after launch.
    case launch
    /// The user asked (⌘R, toolbar).
    case user
    /// After an action LaunchKeeper executed — its differences are LaunchKeeper's own.
    case action
    /// The watch: a file-system event or the periodic check (the text says which).
    case watch(String)

    /// The trigger text stored with watch events (same style as the CLI's `watch`).
    public var trigger: String {
        switch self {
        case .launch: return "start"
        case .user: return "manual rescan"
        case .action: return "LaunchKeeper action"
        case .watch(let text): return text
        }
    }

    /// Merges two queued reasons into one rescan. An action wins, so its
    /// differences are never reported as someone else's.
    func merged(with other: ScanReason) -> ScanReason {
        if self == .action || other == .action { return .action }
        return other
    }
}

// MARK: - Store

/// Carries the results of one scan from the background task to the main actor.
///
/// `ReceiptsView` and `BackgroundView` are not `Sendable`. They are built
/// once inside the task and never mutated afterwards, so handing them over
/// unchecked is safe; the box exists only to say that to the compiler.
struct ScanBox: @unchecked Sendable {
    let report: ScanReport
    let background: BackgroundView
    let receipts: ReceiptsView
    /// For a fresh scan: where its BTM dump came from; `nil` when the cached one was reused on purpose.
    let freshBTM: FreshBTM?
}

/// Where a fresh scan's Background Task Management dump came from.
enum FreshBTM: Sendable {
    /// The helper read it as root — no Touch ID.
    case quiet
    /// The scan ran `sfltool` itself — macOS asked for Touch ID.
    case prompted
    /// The helper failed; the kept dump was used instead of asking.
    case keptOld
}

/// What the helper's BTM read gave.
public enum QuietBTMRead: Sendable {
    /// No usable helper (not set up, not allowed, another build).
    case unavailable
    /// The dump (the system's and this user's sections).
    case dump(String)
    /// The helper is there but did not deliver (timeout, sfltool failed).
    case failed
}

/// The app's view of the inventory: scan results plus the window's filter state.
///
/// Scans run in a detached task, never on the main thread — a scan spawns
/// `launchctl`, `sfltool`, `pluginkit`, `codesign` … and takes seconds, the
/// first Background Task Management dump after idle even minutes. The dump
/// is kept for the session (`BTMDumpCache`, CLI V0.9) so quick refreshes
/// do not pay for it again.
@MainActor
@Observable
public final class InventoryStore {
    /// All entries of the last complete or partial scan.
    public private(set) var rows: [InventoryRow] = []
    /// `true` while a scan runs; a second refresh is ignored meanwhile.
    public private(set) var isScanning = false
    /// When the last scan finished.
    public private(set) var lastScan: Date?
    /// The scan's self-check lines (the CLI's `doctor` output).
    public private(set) var checks: [String] = []
    /// Non-fatal problems the scan reported.
    public private(set) var warnings: [String] = []
    /// Sources that did not answer — the inventory is incomplete while this is non-empty.
    public private(set) var incompleteLayers: [String] = []
    /// System Settings › Login Items & Extensions, rebuilt (CLI V0.5 view).
    public private(set) var background: BackgroundView?
    /// Installer packages behind the inventory (CLI V0.6 view).
    public private(set) var receipts: ReceiptsView?
    /// Progress text while scanning; explains a slow first Background Task Management dump.
    public private(set) var status = ""

    /// The sidebar's current selection.
    public var selection: SidebarSelection = .all
    /// The selected inventory row, by stable entry key. Lives in the store
    /// (not the view) so other views can jump to an entry (`show(displayID:)`).
    public var selectedKey: String?
    /// The search field's text; matched against names, labels, keys, paths, ids.
    public var search = ""
    /// Hides Apple's own entries — on by default, like the CLI's `list`.
    public var hideApple = true

    private let btmCache = BTMDumpCache()

    /// The session's Background Task Management dump, shared with actions
    /// (`EnginePerformer`) so they do not pay a cold dump of their own.
    public var btmDumpCache: BTMDumpCache { btmCache }
    private let scanner: @Sendable (BTMDumpCache) -> ScanReport

    /// Reads a fresh Background Task Management dump without Touch ID — the
    /// app's privileged helper, as root. `nil` (or a `nil` answer) leaves it
    /// to the scan, which runs `sfltool dumpbtm` itself; macOS then asks for
    /// administrator authentication (TJ 2026-09-28: Touch ID on every fresh
    /// inventory was too much). Set by the app; called off the main actor.
    public var quietBTMReader: (@Sendable () -> QuietBTMRead)?
    /// Whether the last fresh dump came from `quietBTMReader` — fresh dumps
    /// cost no Touch ID then. The watch reads BTM fresh as often as it likes
    /// only while this holds.
    public private(set) var lastFreshBTMWasQuiet = false
    /// When a fresh read last cost something: the scan read BTM itself
    /// (macOS asked for Touch ID) — whether or not that worked, a cancelled
    /// dialog counts, or the watch would ask again every ten minutes (review
    /// 2026-09-28, B1) — or the helper failed and the kept dump was used (a
    /// broken helper must not stall the watch for minutes every ten, C5).
    public private(set) var lastPromptedFreshBTM: Date?
    /// When the session's BTM dump was taken, if there is one.
    public var btmDumpTaken: Date? { btmCache.taken }

    /// Called on the main actor after every finished scan, with its reason.
    /// The watch hangs itself in here, so every scan — manual, after an
    /// action or its own — is compared once and nothing is scanned twice.
    public var onScan: ((ScanReport, ScanReason) -> Void)?

    /// A rescan requested while a scan was running (watch or action only).
    /// Dropping it could hide a change that happened during the scan.
    private var queued: (reuseBTM: Bool, reason: ScanReason)?

    /// The entries the user has already seen, kept across launches; `nil`
    /// keeps nothing (the default — no test writes into a home).
    private let seen: SeenLedger?
    /// Keys of the entries that are new since the inventory was last marked
    /// as seen (`markAllSeen()`), by the last scan. Empty without a ledger
    /// and on the very first scan, which only sets the starting point.
    public private(set) var recentKeys: Set<String> = []
    /// When the inventory was last marked as seen; `nil` before the first scan with a ledger.
    public private(set) var seenSince: Date?

    /// Creates the store.
    /// - Parameters:
    ///   - scanner: Produces a scan report. Defaults to a full
    ///     `ScanCoordinator` scan of this Mac; tests inject a stub.
    ///   - seen: Where the already seen entries are remembered for "new
    ///     since last look"; `nil` remembers nothing.
    public init(scanner: (@Sendable (BTMDumpCache) -> ScanReport)? = nil, seen: SeenLedger? = nil) {
        self.scanner = scanner ?? { cache in
            ScanCoordinator(environment: ScanEnvironment(btmCache: cache)).perform(options: ScanOptions())
        }
        self.seen = seen
        seenSince = seen?.load()?.since
    }

    /// Scans the Mac again and replaces the store's contents.
    ///
    /// - Parameters:
    ///   - reuseBTM: `true` reuses the session's Background Task
    ///     Management dump (quick refresh, ⌘R); `false` asks the daemon again
    ///     (⇧⌘R), which can take minutes after the daemon sat idle.
    ///   - reason: Why the scan runs; passed to `onScan`. A watch or action
    ///     rescan that arrives while a scan runs is queued, not dropped.
    public func refresh(reuseBTM: Bool = false, reason: ScanReason = .user) async {
        guard !isScanning else {
            if reason != .user && reason != .launch {
                queued = queued.map { (reuseBTM: $0.reuseBTM && reuseBTM, reason: $0.reason.merged(with: reason)) }
                    ?? (reuseBTM: reuseBTM, reason: reason)
            }
            return
        }
        isScanning = true
        status = reuseBTM || btmCache.text != nil
            ? String(localized: "Inventar wird gelesen …")
            : String(localized: "Inventar wird gelesen — die erste Abfrage der Hintergrundaufgaben kann einige Minuten dauern …")
        btmCache.preferCached = reuseBTM
        let scanner = self.scanner
        let cache = btmCache
        let quietReader = reuseBTM ? nil : quietBTMReader
        let box = await Task.detached(priority: .userInitiated) { () -> ScanBox in
            // A fresh dump from the helper is kept and used like a cached one;
            // without a helper the scan runs sfltool itself (and macOS asks).
            // A helper that is there but failed (timeout) does not hand the
            // user a dialog instead: the kept dump is used (review C5).
            var fresh: FreshBTM?
            if !reuseBTM {
                switch quietReader?() ?? .unavailable {
                case .dump(let text):
                    cache.store(text)
                    cache.preferCached = true
                    fresh = .quiet
                case .failed where cache.text != nil:
                    cache.preferCached = true
                    fresh = .keptOld
                case .failed, .unavailable:
                    fresh = .prompted
                }
            }
            let report = scanner(cache)
            // The receipts view checks every path each receipt lists (tens of
            // thousands) — it belongs in the background task, not on the main actor.
            return ScanBox(report: report, background: BackgroundView.build(from: report),
                           receipts: ReceiptsView.build(from: report), freshBTM: fresh)
        }.value
        switch box.freshBTM {
        case .quiet?: lastFreshBTMWasQuiet = true
        case .prompted?:
            lastFreshBTMWasQuiet = false
            lastPromptedFreshBTM = Date()
        case .keptOld?:
            lastFreshBTMWasQuiet = false
            lastPromptedFreshBTM = Date()
        case nil: break
        }
        apply(box.report)
        background = box.background
        receipts = box.receipts
        isScanning = false
        status = ""
        onScan?(box.report, reason)
        if let next = queued {
            queued = nil
            await refresh(reuseBTM: next.reuseBTM, reason: next.reason)
        }
    }

    /// Replaces the rows and scan diagnostics with a finished report.
    ///
    /// Also the seam tests use to fill the store without scanning.
    /// - Parameter report: A finished scan.
    public func apply(_ report: ScanReport) {
        rows = report.items.map(InventoryRow.init)
        checks = report.checks
        warnings = report.warnings
        incompleteLayers = report.incompleteLayers
        lastScan = Date()
        updateRecent()
    }

    /// Works out what is new against the ledger. The first scan ever only
    /// sets the starting point: everything on a Mac is "new" to a fresh
    /// install, and a tile saying so would be noise.
    private func updateRecent() {
        guard let seen, !rows.isEmpty else { recentKeys = []; return }
        let current = Set(rows.map(\.id))
        guard let state = seen.load() else {
            // No ledger yet (or an unreadable one): start here — but only
            // from a complete scan, or the missing source would count as new later.
            if incompleteLayers.isEmpty {
                let state = SeenLedger.State(since: Date(), keys: current)
                seen.save(state)
                seenSince = state.since
            }
            recentKeys = []
            return
        }
        seenSince = state.since
        recentKeys = current.subtracting(state.keys)
    }

    /// Marks everything in the inventory as seen: "new since last look"
    /// starts again from now.
    ///
    /// After a complete scan the ledger becomes exactly the current
    /// entries. After an incomplete one the current entries are added to
    /// it instead — the entries of a source that did not answer must not
    /// come back as "new" with the next complete scan.
    ///
    /// Two kinds of keys never leave the ledger: network listeners, which
    /// are in the inventory only while their program runs and would come
    /// back as "new" with every start (review 2026-12-16, S1) — and
    /// nothing is marked at all after an incomplete scan without a ledger,
    /// which would start one that misses a whole source (S2).
    /// New entries the Apple toggle hides stay new: the user has not seen them.
    public func markAllSeen(now: Date = Date()) {
        guard let seen, !rows.isEmpty else { return }
        let known = seen.load()?.keys
        guard incompleteLayers.isEmpty || known != nil else { return }
        let hidden = hideApple ? Set(rows.filter { recentKeys.contains($0.id) && $0.isAppleInternal }.map(\.id)) : []
        var keys = Set(rows.map(\.id)).subtracting(hidden)
        if incompleteLayers.isEmpty {
            keys.formUnion((known ?? []).filter { $0.hasPrefix(BackgroundItem.listenerKeyPrefix) })
        } else {
            keys.formUnion(known ?? [])
        }
        seen.save(SeenLedger.State(since: now, keys: keys))
        seenSince = now
        recentKeys = hidden
    }

    /// The new entries the views count: like every count, without Apple's
    /// own entries while those are hidden.
    public var recentCount: Int { count(.recent) }

    /// The rows the table shows: sidebar selection, then the Apple toggle, then the search.
    public var visibleRows: [InventoryRow] {
        rows.filter { row in
            if hideApple && row.isAppleInternal { return false }
            switch selection {
            case .all: break
            case .recent: guard recentKeys.contains(row.id) else { return false }
            case .orphans: guard row.item.orphaned else { return false }
            case .category(let category): guard matches(row, category) else { return false }
            // Dedicated views do not filter the table (it is not shown for them).
            case .overview, .background, .receipts, .leftovers, .apps, .quarantine, .watch, .queue, .history: break
            }
            return Self.matches(row, search: search)
        }
    }

    /// Number of entries behind a sidebar item.
    ///
    /// Honours the Apple toggle but not the search, so the counts stay
    /// stable while typing.
    /// - Parameter selection: The sidebar item.
    /// - Returns: The entry count; 0 for dedicated views.
    public func count(_ selection: SidebarSelection) -> Int {
        rows.filter { row in
            if hideApple && row.isAppleInternal { return false }
            switch selection {
            case .all: return true
            case .recent: return recentKeys.contains(row.id)
            case .orphans: return row.item.orphaned
            case .category(let category): return matches(row, category)
            case .overview, .background, .receipts, .leftovers, .apps, .quarantine, .watch, .queue, .history: return false
            }
        }.count
    }

    /// Whether a row belongs to a category.
    ///
    /// "Scheduled" is a view, as in the CLI: its own entries (cron, at,
    /// pmset …) plus launch items that carry a schedule. A launchd timer
    /// stays a launch item and appears in both.
    private func matches(_ row: InventoryRow, _ category: ItemCategory) -> Bool {
        if category == .scheduled, row.item.metadata["schedule"] != nil { return true }
        return row.item.category == category
    }

    /// Case-insensitive search over name, label, key, path, executable, bundle id, team and app.
    /// - Parameters:
    ///   - row: The row to test.
    ///   - search: The search text; empty or whitespace matches everything.
    /// - Returns: `true` when any of the fields contains the text.
    public static func matches(_ row: InventoryRow, search: String) -> Bool {
        let needle = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !needle.isEmpty else { return true }
        let item = row.item
        return [item.displayName, item.label, item.key, item.path, item.executable, item.bundleIdentifier,
                item.teamIdentifier, item.parentApplication]
            .compactMap { $0?.lowercased() }
            .contains { $0.contains(needle) }
    }

    /// Categories that currently have entries — empty ones stay out of the sidebar.
    public var categories: [ItemCategory] {
        ItemCategory.allCases.filter { count(.category($0)) > 0 }
    }

    /// Jumps to an inventory entry: all entries, no search filter, the entry selected.
    ///
    /// The dedicated views refer to entries by the display id of the scan
    /// they were built from — the same scan the rows come from, so the id is
    /// unambiguous here (it would not be across scans).
    /// - Parameter displayID: `BackgroundItem.id` from the current scan.
    public func show(displayID: String) {
        guard let row = rows.first(where: { $0.item.id == displayID }) else { return }
        search = ""
        if hideApple && row.isAppleInternal { hideApple = false }
        selection = .all
        selectedKey = row.id
    }

    /// Selects an entry by its stable key (a watch event, a notification).
    ///
    /// Clears the search and shows Apple's entries when needed, so the row
    /// is visible in the table.
    /// - Parameter key: The entry key.
    /// - Returns: `false` when the entry is not in the inventory (any more).
    @discardableResult
    public func reveal(key: String) -> Bool {
        guard let row = rows.first(where: { $0.id == key }) else { return false }
        search = ""
        if hideApple && row.isAppleInternal { hideApple = false }
        selection = .all
        selectedKey = row.id
        return true
    }

    /// The current scan's entries by display id — for views built from the
    /// same scan that refer to entries that way (background components).
    public var itemsByDisplayID: [String: BackgroundItem] {
        Dictionary(rows.map { ($0.item.id, $0.item) }, uniquingKeysWith: { first, _ in first })
    }

    /// Looks up a row by its stable key.
    /// - Parameter key: The table selection; `nil` when nothing is selected.
    /// - Returns: The row, or `nil` when the key is unknown (e.g. gone after a rescan).
    public func row(for key: String?) -> InventoryRow? {
        guard let key else { return nil }
        return rows.first { $0.id == key }
    }
}

extension ItemCategory {
    /// The category's name in the user's language. The kit's `title` is the
    /// CLI's English name; the app names categories like macOS does in German
    /// (handbook review 2026-10-31: the German sidebar showed English names).
    public var localizedTitle: String {
        switch self {
        case .launchItems: return String(localized: "Hintergrunddienste (launchd)")
        case .loginItems: return String(localized: "Anmeldeobjekte & Hintergrund")
        case .appExtensions: return String(localized: "App-Erweiterungen")
        case .systemExtensions: return String(localized: "System- und Kernel-Erweiterungen")
        case .privilegedHelpers: return String(localized: "Privilegierte Hilfsprogramme")
        case .scheduled: return String(localized: "Geplante Aufgaben")
        case .legacy: return String(localized: "Veraltete Autostarts")
        case .shellStartup: return String(localized: "Shell-Startdateien")
        case .pluginDirectories: return String(localized: "Plug-in-Ordner")
        case .network: return String(localized: "Netzwerk")
        case .profiles: return String(localized: "Profile / MDM")
        case .privacy: return String(localized: "Datenschutz (TCC)")
        }
    }
}
