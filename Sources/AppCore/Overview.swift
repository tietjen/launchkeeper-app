//
//  Overview.swift
//  AppCore — the start page "Übersicht" (v2 Phase 4): what there is to do,
//  as tiles that lead to the list behind each number, and the state of the
//  things LaunchKeeper depends on. Pure values here; the view draws them.
//

import Foundation
import LaunchKeeperKit

// MARK: - Seen entries

/// Remembers which inventory entries the user has already seen, across
/// launches — the base of "new since last look".
///
/// One small JSON file in the app's own Application Support folder. It
/// holds entry keys only (labels and paths of startup items, as the
/// inventory shows them) and is never sent anywhere.
public struct SeenLedger: Sendable {
    /// What the ledger holds.
    public struct State: Codable, Equatable, Sendable {
        /// When the inventory was last marked as seen.
        public var since: Date
        /// The stable keys of the entries that were there then.
        public var keys: Set<String>

        /// Creates a state.
        public init(since: Date, keys: Set<String>) {
            self.since = since
            self.keys = keys
        }
    }

    /// The file.
    public var url: URL

    /// Creates a ledger at a file.
    public init(url: URL) { self.url = url }

    /// The app's ledger: `seen.json` next to the queue's file.
    public static var standard: SeenLedger? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first.map {
            SeenLedger(url: $0.appendingPathComponent("de.paranoidsecurity.LaunchKeeper/seen.json"))
        }
    }

    /// Reads the ledger; `nil` when there is none or it cannot be read
    /// (the next complete scan then starts a new one).
    public func load() -> State? {
        guard let data = try? Data(contentsOf: url), data.count < 8_000_000 else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(State.self, from: data)
    }

    /// Writes the ledger (atomically, for the user only from the first byte). Failing
    /// to write is not an error worth a dialog: the entries simply stay "new".
    public func save(_ state: State) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(state) else { return }
        // Created 0600 in a 0700 folder, never readable in between (as the queue's file).
        _ = QueueModel.writeOwnerOnly(data, to: url)
    }
}

// MARK: - Tiles

/// One tile of the overview.
public struct OverviewTile: Identifiable, Equatable, Sendable {
    /// What a tile is about — also its identity and its order.
    public enum Kind: String, CaseIterable, Sendable {
        /// Entries that are new since the inventory was last marked as seen.
        case recent
        /// Entries whose program is provably gone.
        case orphans
        /// Queue items that failed or were refused.
        case queueProblems
        /// Queue items waiting to be run.
        case queuePending
        /// Quarantine entries older than the threshold.
        case quarantineDue
        /// Apps that are gone but left files behind.
        case leftovers
        /// Apps with a newer version on offer — only after a check the user started.
        case updates
        /// The helper needs the user: a restart after an update, or approval.
        case helper
        /// The inventory misses a source.
        case incomplete
        /// State: the inventory as a whole.
        case inventory
        /// State: the quarantine as a whole.
        case quarantine
        /// State: the watch.
        case watch
        /// State: the leftovers check has not run yet.
        case leftoversUnchecked
        /// State: the helper.
        case helperState
        /// State: the per-user ledger service.
        case ledgerService
        /// State: Full Disk Access.
        case access
    }

    /// How much a tile asks for attention.
    public enum Weight: Sendable {
        /// Something to look at.
        case attention
        /// Something that went wrong.
        case problem
        /// Plain state.
        case neutral
        /// Fine as it is.
        case good
    }

    /// Where a click on the tile leads.
    public enum Destination: Equatable, Sendable {
        /// A view of the main window.
        case view(SidebarSelection)
        /// The Settings window.
        case settings
        /// Nowhere — the tile only informs.
        case none
    }

    /// What the tile is about.
    public var kind: Kind
    /// The big figure or word ("3", "aus").
    public var value: String
    /// The line under the title, saying what the figure means.
    public var detail: String
    /// How much attention it asks for.
    public var weight: Weight
    /// Where a click leads.
    public var destination: Destination

    /// The tile's identity: there is one tile per kind.
    public var id: Kind { kind }
}

/// What the overview needs to know — plain values, gathered by the view
/// from the app's models.
public struct OverviewInput: Equatable, Sendable {
    /// The helper as the overview cares about it.
    public enum Helper: Equatable, Sendable {
        /// Never set up — administrator actions go to the Terminal. A choice, not a problem.
        case notSetUp
        /// Registered, waiting for the user's approval in System Settings.
        case needsApproval
        /// Running an older build than this app brings — needs a restart.
        case outdated(running: String?)
        /// Set up, allowed and current.
        case ready(version: String?)
    }

    /// `true` once a scan has delivered entries.
    public var scanned = false
    /// Entries in the inventory (as counted with the Apple toggle).
    public var entries = 0
    /// When the last scan finished.
    public var lastScan: Date?
    /// Sources that did not answer in the last scan.
    public var incompleteLayers: [String] = []
    /// New entries since the inventory was marked as seen.
    public var recent = 0
    /// When it was last marked as seen.
    public var seenSince: Date?
    /// Orphaned entries.
    public var orphans = 0
    /// Queue items that failed or were refused.
    public var queueProblems = 0
    /// Queue items not finished and not a problem.
    public var queuePending = 0
    /// Quarantine entries.
    public var quarantineEntries = 0
    /// What the quarantine takes up; `nil` while not measured.
    public var quarantineSize: EntrySize?
    /// Due quarantine entries.
    public var quarantineDue = 0
    /// What the due entries take up; `nil` while not measured.
    public var quarantineDueSize: EntrySize?
    /// The threshold in days (0 = no suggestion).
    public var suggestAfterDays = 0
    /// Gone apps with leftovers; `nil` while that check has not run.
    public var leftovers: Int?
    /// Whether the watch is on.
    public var watching = false
    /// Changes the watch noticed that were not LaunchKeeper's own.
    public var watchEvents = 0
    /// The helper.
    public var helper = Helper.notSetUp
    /// The per-user ledger service.
    public var ledgerService = LedgerServiceModel.Condition.unavailable
    /// `true` when a restart left the ledger service off (`LedgerServiceModel.restartFailed`).
    public var ledgerRestartFailed = false
    /// When the ledger was last brought up to date.
    public var ledgerUpdated: Date?
    /// The app's Full Disk Access.
    public var access = FullDiskAccess.unknown
    /// When the user last had the update sources asked; `nil` = never in this run.
    public var updatesChecked: Date?
    /// Apps with a newer version, as that check found.
    public var updatesAvailable = 0

    /// Creates an input with nothing known yet.
    public init() {}
}

/// The overview's content, worked out from an `OverviewInput`.
public struct OverviewSummary: Equatable, Sendable {
    /// What asks for the user: only tiles with something behind them. Empty = nothing to do.
    public var todo: [OverviewTile]
    /// The state of things, always shown.
    public var state: [OverviewTile]

    /// Builds the overview.
    /// - Parameter input: What the app knows right now.
    /// - Returns: The tiles, in the order they are shown.
    public static func build(from input: OverviewInput) -> OverviewSummary {
        var todo: [OverviewTile] = []
        func add(_ kind: OverviewTile.Kind, _ value: String, _ detail: String, _ weight: OverviewTile.Weight,
                 _ destination: OverviewTile.Destination) {
            todo.append(OverviewTile(kind: kind, value: value, detail: detail, weight: weight, destination: destination))
        }
        if !input.incompleteLayers.isEmpty {
            add(.incomplete, "!", String(localized: "Das Inventar ist unvollständig: \(input.incompleteLayers.joined(separator: ", ")) hat nicht geantwortet. ⇧⌘R versucht es erneut."),
                .problem, .none)
        }
        if input.recent > 0 {
            // The figure stands above the sentence, so the sentences carry no number of their own.
            add(.recent, "\(input.recent)",
                input.seenSince.map { String(localized: "Seit dem \(OverviewText.day($0)) dazugekommen. Sieh nach, ob du sie kennst.") }
                    ?? String(localized: "Neu dazugekommen. Sieh nach, ob du sie kennst."),
                .attention, .view(.recent))
        }
        if input.orphans > 0 {
            add(.orphans, "\(input.orphans)",
                String(localized: "Das Programm dahinter gibt es nicht mehr. Solche Einträge starten nichts mehr und können weg."),
                .attention, .view(.orphans))
        }
        if input.queueProblems > 0 {
            add(.queueProblems, "\(input.queueProblems)",
                String(localized: "In der Warteschlange fehlgeschlagen oder abgelehnt. Dort steht, warum."),
                .problem, .view(.queue))
        }
        if input.queuePending > 0 {
            add(.queuePending, "\(input.queuePending)",
                String(localized: "In der Warteschlange, noch offen — auch, was von Hand zu erledigen ist."),
                .attention, .view(.queue))
        }
        if input.quarantineDue > 0 {
            add(.quarantineDue, "\(input.quarantineDue)",
                input.quarantineDueSize.map { String(localized: "In der Quarantäne, älter als \(input.suggestAfterDays) Tage, belegt \(QuarantineText.size($0)). Ein Vorschlag zum Löschen, mehr nicht.") }
                    ?? String(localized: "In der Quarantäne, älter als \(input.suggestAfterDays) Tage. Ein Vorschlag zum Löschen, mehr nicht."),
                .attention, .view(.quarantine))
        }
        if let leftovers = input.leftovers, leftovers > 0 {
            add(.leftovers, "\(leftovers)",
                String(localized: "Gelöschte Apps mit zurückgelassenen Dateien: Einstellungen, Caches, App-Daten."),
                .attention, .view(.leftovers))
        }
        if let checked = input.updatesChecked, input.updatesAvailable > 0 {
            add(.updates, "\(input.updatesAvailable)",
                String(localized: "Apps mit einer neueren Version, geprüft \(OverviewText.time(checked)). „Apps“ zeigt, woher sie käme und ob sie sich prüfen ließe."),
                .attention, .view(.apps))
        }
        switch input.helper {
        case .needsApproval:
            add(.helper, "!", String(localized: "Das Hilfsprogramm wartet auf deine Freigabe in den Systemeinstellungen."),
                .problem, .settings)
        case .outdated(let running):
            add(.helper, "!", String(localized: "Es läuft noch Version \(running ?? "?") des Hilfsprogramms. Nach einem Neustart in den Einstellungen geht wieder alles."),
                .problem, .settings)
        case .notSetUp, .ready: break
        }

        var state: [OverviewTile] = []
        func show(_ kind: OverviewTile.Kind, _ value: String, _ detail: String, _ weight: OverviewTile.Weight,
                  _ destination: OverviewTile.Destination) {
            state.append(OverviewTile(kind: kind, value: value, detail: detail, weight: weight, destination: destination))
        }
        show(.inventory, input.scanned ? "\(input.entries)" : "…",
             input.lastScan.map { String(localized: "Im Inventar, zuletzt eingelesen \(OverviewText.time($0)).") }
                 ?? String(localized: "Das Inventar wird eingelesen."),
             .neutral, .view(.all))
        show(.quarantine, "\(input.quarantineEntries)",
             input.quarantineEntries == 0
                 ? String(localized: "Die Quarantäne ist leer.")
                 : String(localized: "In der Quarantäne, belegt \(QuarantineText.size(input.quarantineSize))."),
             .neutral, .view(.quarantine))
        show(.watch, input.watching ? String(localized: "an") : String(localized: "aus"),
             !input.watching ? String(localized: "Die Beobachtung ist aus: Neue Autostart-Einträge fallen erst beim nächsten Einlesen auf.")
                 : input.watchEvents == 0 ? String(localized: "Die Beobachtung läuft und hat nichts Fremdes bemerkt.")
                 : String(localized: "Die Beobachtung läuft. Bemerkte Änderungen, die nicht von LaunchKeeper stammen: \(input.watchEvents)."),
             input.watching ? (input.watchEvents > 0 ? .attention : .good) : .neutral, .view(.watch))
        // The check takes half a minute and reads other apps' folders: it
        // runs when the user opens the view, not by itself at launch (review S4).
        if input.leftovers == nil {
            show(.leftoversUnchecked, "?",
                 String(localized: "Noch nicht geprüft. Ein Klick öffnet die Ansicht und prüft, welche gelöschten Apps Dateien zurückgelassen haben — das dauert etwa eine halbe Minute."),
                 .neutral, .view(.leftovers))
        }
        switch input.helper {
        case .notSetUp:
            show(.helperState, String(localized: "aus"),
                 String(localized: "Das Hilfsprogramm ist nicht eingerichtet. Änderungen auf Systemebene gehen dann nur im Terminal."),
                 .neutral, .settings)
        case .needsApproval:
            show(.helperState, "!", String(localized: "Das Hilfsprogramm wartet auf deine Freigabe."), .problem, .settings)
        case .outdated:
            show(.helperState, "!", String(localized: "Das Hilfsprogramm muss neu gestartet werden."), .problem, .settings)
        case .ready(let version):
            show(.helperState, String(localized: "bereit"),
                 version.map { String(localized: "Das Hilfsprogramm ist eingerichtet und aktuell (\($0)).") }
                     ?? String(localized: "Das Hilfsprogramm ist eingerichtet."), .good, .settings)
        }
        switch input.ledgerService {
        case .unavailable: break
        case .off where input.ledgerRestartFailed:
            show(.ledgerService, "!", String(localized: "Der Protokoll-Dienst ließ sich nach dem Neustart nicht wieder einschalten."),
                 .problem, .settings)
        case .off:
            show(.ledgerService, String(localized: "aus"),
                 String(localized: "Das App-Protokoll wird nicht im Hintergrund geführt. „Apps“ zeigt dann nur den Stand von jetzt."),
                 .neutral, .settings)
        case .needsApproval:
            show(.ledgerService, "!", String(localized: "Der Protokoll-Dienst wartet auf deine Freigabe."), .problem, .settings)
        case .silent:
            show(.ledgerService, "?", String(localized: "Der Protokoll-Dienst ist eingeschaltet, meldet sich aber nicht."),
                 .attention, .settings)
        case .outdated:
            show(.ledgerService, "!", String(localized: "Der Protokoll-Dienst läuft noch in einer älteren Version."),
                 .attention, .settings)
        case .running:
            show(.ledgerService, String(localized: "läuft"),
                 input.ledgerUpdated.map { String(localized: "Das App-Protokoll wird geführt, zuletzt abgeglichen \(OverviewText.time($0)).") }
                     ?? String(localized: "Das App-Protokoll wird geführt."), .good, .view(.apps))
        }
        switch input.access {
        case .granted:
            show(.access, String(localized: "erteilt"),
                 String(localized: "Festplattenvollzugriff: LaunchKeeper kann auch die Reste gelöschter Apps in ~/Library/Containers verschieben."),
                 .good, .settings)
        case .denied:
            show(.access, String(localized: "nicht erteilt"),
                 String(localized: "Ohne Festplattenvollzugriff bleiben Reste in ~/Library/Containers liegen. Alles andere geht ohne."),
                 .neutral, .settings)
        case .unknown:
            show(.access, "?", String(localized: "Ob Festplattenvollzugriff erteilt ist, lässt sich gerade nicht feststellen."),
                 .neutral, .settings)
        }
        return OverviewSummary(todo: todo, state: state)
    }
}

/// The overview's words that are not sentences of their own.
public enum OverviewText {
    /// A tile's title.
    public static func title(_ kind: OverviewTile.Kind) -> String {
        switch kind {
        case .recent: return String(localized: "Neu seit letztem Blick")
        case .orphans: return String(localized: "Verwaist")
        case .queueProblems: return String(localized: "Aufträge mit Problem")
        case .queuePending: return String(localized: "Aufträge offen")
        case .quarantineDue: return String(localized: "Quarantäne: fällig")
        case .leftovers, .leftoversUnchecked: return String(localized: "App-Reste")
        case .updates: return String(localized: "Updates")
        case .helper, .helperState: return String(localized: "Hilfsprogramm")
        case .ledgerService: return String(localized: "App-Protokoll")
        case .incomplete: return String(localized: "Inventar unvollständig")
        case .inventory: return String(localized: "Inventar")
        case .quarantine: return String(localized: "Quarantäne")
        case .watch: return String(localized: "Beobachtung")
        case .access: return String(localized: "Festplattenvollzugriff")
        }
    }

    /// A tile's SF Symbol.
    public static func symbol(_ kind: OverviewTile.Kind) -> String {
        switch kind {
        case .recent: return "sparkles"
        case .orphans: return "exclamationmark.triangle"
        case .queueProblems: return "xmark.octagon"
        case .queuePending: return "tray.full"
        case .quarantineDue: return "clock.badge.xmark"
        case .leftovers, .leftoversUnchecked: return "leaf"
        case .updates: return "arrow.down.circle"
        case .helper, .helperState: return "lock.shield"
        case .ledgerService: return "clock.arrow.circlepath"
        case .incomplete: return "exclamationmark.circle"
        case .inventory: return "list.bullet"
        case .quarantine: return "archivebox"
        case .watch: return "eye"
        case .access: return "externaldrive.badge.checkmark"
        }
    }

    /// A day as the user's locale writes it ("12.12.2026").
    public static func day(_ date: Date) -> String {
        date.formatted(date: .numeric, time: .omitted)
    }

    /// "heute um 14:02" style: date and time, short.
    public static func time(_ date: Date) -> String {
        date.formatted(date: .abbreviated, time: .shortened)
    }
}
