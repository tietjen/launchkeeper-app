//
//  AppsModel.swift
//  AppCore — the "Apps" view (ledger project, Phase 2; kit 0.17): the
//  installed apps, what starts on their behalf, and what on disk belongs
//  to each of them.
//
//  Read-only. The view explains; it removes nothing. Everything it shows
//  comes from the kit's `InstalledApps`, `AppGrouping` and `AppAttribution`
//  — the same code as `launchkeeper apps` and `launchkeeper list --by-app`.
//

import Foundation
import Observation
import LaunchKeeperKit

/// One confidence level of an app's ledger with its entries.
public struct LedgerSection: Identifiable, Equatable, Sendable {
    /// How sure the kit is that the entries belong to the app.
    public let confidence: LedgerConfidence
    /// The entries, in the kit's order (the bundle first, then by path).
    public let entries: [LedgerEntry]

    /// The level's name — one section per level.
    public var id: String { confidence.rawValue }

    /// Splits a ledger by confidence: certain, likely, unclear — empty levels left out.
    /// - Parameter entries: The ledger as `AppAttribution.entries(for:)` returns it.
    public static func build(_ entries: [LedgerEntry]) -> [LedgerSection] {
        [LedgerConfidence.certain, .likely, .unclear].compactMap { level in
            let part = entries.filter { $0.confidence == level }
            return part.isEmpty ? nil : LedgerSection(confidence: level, entries: part)
        }
    }
}

/// State of the "Apps" view.
///
/// The app list (with signatures: team and app groups) is read on first
/// appearance, off the main actor — about a second for a hundred apps. The
/// inventory is grouped under the apps whenever it changes. A ledger is
/// worked out when its app is selected and kept until the next reload.
@MainActor
@Observable
public final class AppsModel {
    /// What the model reads from the Mac — replaced in tests.
    public struct Sources: Sendable {
        /// The installed apps, with their signatures resolved.
        public var apps: @Sendable () -> [AppIdentity]
        /// The inventory under the apps.
        public var group: @Sendable ([BackgroundItem], [AppIdentity]) -> [AppGroup]
        /// One app's ledger; the second argument is every installed app.
        public var ledger: @Sendable (AppIdentity, [AppIdentity]) -> [LedgerEntry]
        /// The kept ledger's records (kit 0.18) — empty when no ledger is kept.
        public var records: @Sendable () -> [AppLedgerRecord]

        /// Creates the sources.
        public init(apps: @escaping @Sendable () -> [AppIdentity],
                    group: @escaping @Sendable ([BackgroundItem], [AppIdentity]) -> [AppGroup],
                    ledger: @escaping @Sendable (AppIdentity, [AppIdentity]) -> [LedgerEntry],
                    records: @escaping @Sendable () -> [AppLedgerRecord] = { [] }) {
            self.apps = apps
            self.group = group
            self.ledger = ledger
            self.records = records
        }

        /// The real Mac. Containers are looked INTO only with Full Disk
        /// Access: without it macOS may raise its "access data from other
        /// apps" dialog, and the kit then treats every container as
        /// holding user data.
        public static let live = Sources(
            apps: { InstalledApps.list().map { $0.resolvingSignature() } },
            group: { AppGrouping.group($0, apps: $1) },
            ledger: { app, all in
                AppAttribution(others: all.filter { $0.path != app.path },
                               inspectContainers: FullDiskAccess.status() == .granted).entries(for: app)
            },
            records: { LedgerStore().contents().records })
    }

    /// Every installed app, by name.
    public private(set) var apps: [AppIdentity] = []
    /// The inventory by app: installed apps that start something, bundles
    /// outside the application folders, and the rest.
    public private(set) var groups: [AppGroup] = []
    /// `true` while the app list is read.
    public private(set) var isLoading = false
    /// `true` once the app list has been read.
    public private(set) var loaded = false
    /// Ledgers worked out so far, by group id (the bundle path).
    public private(set) var ledgers: [String: [LedgerEntry]] = [:]
    /// The group ids whose ledger is being worked out.
    public private(set) var ledgerLoading: Set<String> = []
    /// The kept ledger's record of each installed app, by bundle path —
    /// empty while no ledger is kept. The view takes dates from it; what
    /// belongs to the app is always worked out fresh. A record counts only
    /// for the app it was written for: same path AND same bundle
    /// identifier (`LedgerStore.key(for:)`) — another app that took the
    /// path does not inherit the old one's dates.
    public private(set) var records: [String: AppLedgerRecord] = [:]
    /// Apps whose bundle is gone but that left something behind, by name.
    public private(set) var removed: [AppLedgerRecord] = []
    /// The selected row: `AppGroup.id`, or `removedID(_:)` for a removed app.
    public var selection: String?
    /// Filters the list by name, bundle id, team or path.
    public var search = ""
    /// Shows only apps that start something on their own.
    public var onlyWithEntries = false

    private let sources: Sources
    /// The items of the last grouping — grouped again after the app list changed.
    private var items: [BackgroundItem] = []
    /// Counts finished reloads: a ledger that belongs to an older app list
    /// is dropped, and a view that shows a ledger asks for it again. It
    /// changes in the same step that forgets the ledgers — a view that
    /// reacts to it never finds an old ledger still in place.
    public private(set) var generation = 0
    /// Counts groupings: only the newest one's result is kept.
    private var grouping = 0

    /// Creates the model.
    /// - Parameter sources: What it reads; default: the real Mac.
    public init(sources: Sources = .live) {
        self.sources = sources
    }

    /// Reads the app list again and groups the last inventory under it.
    /// Ledgers are forgotten: they describe the disk as it was. A call
    /// while one runs is ignored.
    public func reload() async {
        guard !isLoading else { return }
        isLoading = true
        let read = sources.apps
        let readRecords = sources.records
        let (list, kept) = await Task.detached(priority: .userInitiated) {
            (read().sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }, readRecords())
        }.value
        // One step, no await in between: new list, no old ledgers, new generation.
        apps = list
        let byKey = Dictionary(kept.filter { $0.removedSince == nil }.map { ($0.id, $0) },
                               uniquingKeysWith: { first, _ in first })
        records = Dictionary(list.compactMap { app in byKey[LedgerStore.key(for: app)].map { (app.path, $0) } },
                             uniquingKeysWith: { first, _ in first })
        // An app that is installed again is not "removed", whatever an older record says.
        let installedKeys = Set(list.map { LedgerStore.key(for: $0) })
        removed = kept.filter { $0.removedSince != nil && !installedKeys.contains($0.id) && !$0.existing.isEmpty }
        ledgers = [:]
        ledgerLoading = []
        generation += 1
        isLoading = false
        loaded = true
        await regroup(items)
    }

    /// Groups an inventory under the apps.
    /// - Parameter items: The entries the inventory shows (the caller
    ///   applies "hide Apple").
    public func regroup(_ items: [BackgroundItem]) async {
        self.items = items
        guard loaded else { return }
        grouping += 1
        let run = grouping
        let group = sources.group
        let input = Carry(value: (items, apps))
        let result = await Task.detached(priority: .userInitiated) { group(input.value.0, input.value.1) }.value
        // A newer grouping started meanwhile (new scan, new app list): its
        // result is the answer, whichever of the two finishes last.
        guard run == grouping else { return }
        groups = result
    }

    /// Works out the ledger of an installed app, once.
    /// - Parameter id: The row (`AppGroup.id`); rows without an installed app have no ledger.
    public func loadLedger(for id: String) async {
        guard ledgers[id] == nil, !ledgerLoading.contains(id),
              let app = apps.first(where: { $0.path == id }) else { return }
        ledgerLoading.insert(id)
        let run = generation
        let ledger = sources.ledger
        let all = apps
        let entries = await Task.detached(priority: .userInitiated) { ledger(app, all) }.value
        // A reload meanwhile forgot everything, this marker included; the
        // result describes the old app list and is dropped.
        guard run == generation else { return }
        ledgerLoading.remove(id)
        ledgers[id] = entries
    }

    // MARK: Rows

    /// The installed apps as rows: every app, with what starts on its behalf.
    public var installed: [AppGroup] {
        let byPath = Dictionary(groups.filter { $0.kind == .installed }.map { ($0.id, $0) },
                                uniquingKeysWith: { first, _ in first })
        return apps.map { app in
            byPath[app.path] ?? AppGroup(id: app.path, kind: .installed, app: app, name: app.name,
                                         bundlePath: app.path, present: true)
        }
        .filter { (!onlyWithEntries || !$0.members.isEmpty) && matches($0) }
    }

    /// Entries whose app lies outside the application folders or is gone,
    /// and — last — entries no rule ties to an app.
    public var others: [AppGroup] {
        groups.filter { $0.kind != .installed && !$0.members.isEmpty && matches($0) }
    }

    /// The row with an id, whatever the filters hide.
    /// - Parameter id: `AppGroup.id`.
    public func group(for id: String?) -> AppGroup? {
        guard let id else { return nil }
        if let group = groups.first(where: { $0.id == id }) { return group }
        return apps.first { $0.path == id }.map {
            AppGroup(id: $0.path, kind: .installed, app: $0, name: $0.name, bundlePath: $0.path, present: true)
        }
    }

    /// The selection id of a removed app's record.
    public static func removedID(_ record: AppLedgerRecord) -> String { "removed:" + record.id }

    /// The removed apps as rows, filtered by the search.
    public var removedRows: [AppLedgerRecord] {
        let needle = search.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return removed }
        return removed.filter { record in
            [record.app.name, record.app.path, record.app.bundleIdentifier, record.app.teamIdentifier]
                .contains { $0?.localizedCaseInsensitiveContains(needle) == true }
        }
    }

    /// The removed app behind a selection id, whatever the search hides.
    /// - Parameter id: The selection.
    public func removedRecord(for id: String?) -> AppLedgerRecord? {
        guard let id else { return nil }
        return removed.first { Self.removedID($0) == id }
    }

    /// What the kept ledger recorded for one entry of an installed app.
    /// - Parameters:
    ///   - path: The entry's path.
    ///   - appPath: The app's bundle path.
    public func recorded(_ path: String, of appPath: String) -> LedgerRecordEntry? {
        records[appPath]?.entries.first { $0.entry.path == path }
    }

    /// Apps that carry the same name as another one — their rows show the
    /// path as well (two bundles named "ChatGPT" are a real case).
    public var ambiguousNames: Set<String> {
        Set(Dictionary(grouping: apps, by: { $0.name.lowercased() }).filter { $0.value.count > 1 }.keys)
    }

    /// Whether a row passes the search.
    private func matches(_ group: AppGroup) -> Bool {
        let needle = search.trimmingCharacters(in: .whitespaces)
        guard !needle.isEmpty else { return true }
        let fields = [group.name, group.bundlePath, group.app?.bundleIdentifier, group.app?.teamIdentifier]
        return fields.contains { $0?.localizedCaseInsensitiveContains(needle) == true }
    }
}
