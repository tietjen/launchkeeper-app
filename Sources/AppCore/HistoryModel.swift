//
//  HistoryModel.swift
//  LaunchKeeper — the history (v2 Phase 2, kit 0.15): what was really
//  executed, by the app, its helper or the CLI.
//
//  Who writes:
//    - the kit's engines themselves, for everything the app runs in its own
//      process (`EnginePerformer.history`) and for every CLI run;
//    - the app, for what the privileged helper ran: root keeps no bookkeeping
//      in a home, so the helper only reports and `HistoryRecording` writes.
//  Dry-runs (plans) are never history.
//

import Foundation
import LaunchKeeperKit

// MARK: - Request → record

public extension ActionRequest {
    /// The action in the history's words (the kit's audit operations).
    var historyAction: String? {
        switch self {
        case .remediation(let operation, _):
            return operation == Controllability.removeWorking ? "remove" : operation
        case .leftovers: return "leftovers"
        case .restore: return "quarantine-restore"
        case .purge: return "quarantine-purge"
        case .uninstall: return "uninstall"
        case .manual: return nil
        }
    }

    /// What a record of this request is found by — the same value the kit's
    /// engines write as `HistoryRecord.key`.
    var historyKey: String? {
        switch self {
        case .remediation(_, let key): return key
        case .leftovers(let id): return "app:" + id
        case .restore(let name), .purge(let name, _): return "quarantine:" + name
        case .uninstall(let id): return "pkg:" + id
        case .manual: return nil
        }
    }
}

/// Writes the history for runs the privileged helper executed.
public enum HistoryRecording {
    /// How the kit's batch refuses an entry it was stopped before.
    static let stoppedReason = "stopped before this entry"

    /// The quarantine entry a run was about: the request's own for restore
    /// and purge, otherwise the one named in the undo hint
    /// (`launchkeeper quarantine restore <name>`), when it names one.
    static func quarantine(of request: ActionRequest, undo: String?) -> String? {
        switch request {
        case .restore(let name), .purge(let name, _): return name
        default: break
        }
        guard let undo, let range = undo.range(of: "quarantine restore ") else { return nil }
        let name = undo[range.upperBound...].prefix { !$0.isWhitespace }
        // "<the new quarantine entry>" is the dry-run's placeholder, not a name.
        guard !name.isEmpty, !name.hasPrefix("<"), !name.hasPrefix("'<") else { return nil }
        return name.trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
    }

    /// Records one helper outcome.
    ///
    /// Nothing is written for a plan, for a by-hand request, when the user
    /// cancelled the authentication, or for an entry a stopped batch never
    /// reached — none of that is a run. A run that could not even be handed
    /// to the helper (`neverStarted`) is recorded as refused: nothing changed.
    /// - Parameters:
    ///   - request: What was asked.
    ///   - outcome: What the helper answered.
    ///   - store: The history; its `tool` should be `helper`.
    public static func record(_ request: ActionRequest, outcome: ActionOutcome, in store: HistoryStore) {
        guard let action = request.historyAction, let key = request.historyKey,
              !outcome.authorizationDenied else { return }
        let status: RemediationStatus
        switch outcome.state {
        case .planned: return
        case .done: status = .appliedOk
        case .failed(let detail): status = outcome.neverStarted ? .refused(detail) : .appliedFailed(detail)
        case .refused(let reason):
            // The kit's words for an entry the batch was stopped before.
            guard !reason.hasPrefix(stoppedReason) else { return }
            status = .refused(reason)
        }
        store.record(action: action, target: key, status: status, apply: true,
                     quarantine: quarantine(of: request, undo: outcome.undo), key: key)
    }
}

/// A single-action performer whose executions are written to the history —
/// wrapped around the helper's performer.
public struct RecordingPerformer: ActionPerforming {
    private let base: ActionPerforming
    private let store: HistoryStore

    /// - Parameters:
    ///   - base: The performer that does the work.
    ///   - store: Where its executions are recorded.
    public init(_ base: ActionPerforming, store: HistoryStore) {
        self.base = base
        self.store = store
    }

    /// Performs through the wrapped performer and records an execution.
    public func perform(_ request: ActionRequest, apply: Bool) -> ActionOutcome {
        let outcome = base.perform(request, apply: apply)
        if apply { HistoryRecording.record(request, outcome: outcome, in: store) }
        return outcome
    }
}

/// A batch performer whose executions are written to the history — wrapped
/// around the helper's batch performer. Each entry is recorded when the
/// helper reports it, not when the whole batch returns: a batch can run for
/// a long time, and what already ran as root must be in the history even if
/// the app quits or the connection breaks before the end. One record per
/// request: the final answer is used only for entries never reported.
public struct RecordingBatchPerformer: BatchPerforming {
    private let base: BatchPerforming
    private let store: HistoryStore

    /// - Parameters:
    ///   - base: The performer that does the work.
    ///   - store: Where its executions are recorded.
    public init(_ base: BatchPerforming, store: HistoryStore) {
        self.base = base
        self.store = store
    }

    /// Performs through the wrapped performer and records each execution once.
    public func performBatch(_ requests: [ActionRequest], apply: Bool,
                             shouldContinue: @escaping @Sendable () -> Bool,
                             progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome] {
        guard apply else {
            return base.performBatch(requests, apply: false, shouldContinue: shouldContinue, progress: progress)
        }
        let recorded = Recorded()
        let store = self.store
        let outcomes = base.performBatch(requests, apply: true, shouldContinue: shouldContinue) { index, outcome in
            if requests.indices.contains(index), recorded.claim(index) {
                HistoryRecording.record(requests[index], outcome: outcome, in: store)
            }
            progress(index, outcome)
        }
        for (index, outcome) in outcomes.enumerated() where requests.indices.contains(index) && recorded.claim(index) {
            HistoryRecording.record(requests[index], outcome: outcome, in: store)
        }
        return outcomes
    }

    /// Which positions of the batch are recorded already (progress arrives on any thread).
    private final class Recorded: @unchecked Sendable {
        private let lock = NSLock()
        private var indices = Set<Int>()

        /// - Returns: `true` for the first caller per position.
        func claim(_ index: Int) -> Bool {
            lock.lock(); defer { lock.unlock() }
            return indices.insert(index).inserted
        }
    }
}

// MARK: - Model

/// The history view's state: the records of a time span, filtered, by day.
@MainActor
@Observable
public final class HistoryModel {
    /// How far back the view reads.
    public enum Span: Int, CaseIterable, Sendable, Identifiable {
        case week = 7, month = 30, quarter = 90, year = 365
        /// Everything that is kept.
        case all = 0

        public var id: Int { rawValue }

        /// The menu title.
        public var title: String {
            switch self {
            case .week: return String(localized: "7 Tage")
            case .month: return String(localized: "30 Tage")
            case .quarter: return String(localized: "90 Tage")
            case .year: return String(localized: "12 Monate")
            case .all: return String(localized: "Alles")
            }
        }
    }

    /// The records of one calendar day, newest first.
    public struct Day: Identifiable, Equatable, Sendable {
        /// Start of the day in the user's time zone.
        public var id: Date
        /// That day's records, newest first.
        public var records: [HistoryRecord]
    }

    /// Everything read for `span`, newest first, unfiltered.
    public private(set) var records: [HistoryRecord] = []
    /// At least the last year, whatever `span` says — what `latest(for:)`
    /// searches: the queue's "result according to the history" must not
    /// depend on the period chosen in the history view.
    private var recent: [HistoryRecord] = []
    /// Lines in the files that were no record (skipped).
    public private(set) var unreadableLines = 0
    /// How far back to read; changing it needs `reload()`.
    public var span: Span = .month
    /// Only this action (`HistoryRecord.action`); `nil` = all.
    public var actionFilter: String?
    /// Only this outcome; `nil` = all.
    public var outcomeFilter: HistoryOutcome?
    /// The record selected in the view (`HistoryRecord.id`). Kept here so
    /// another view can lead to a record ("Im Verlauf zeigen").
    public var selection: HistoryRecord.ID?
    /// Months kept (0 = everything), as stored next to the history.
    public private(set) var keepMonths: Int

    private let store: HistoryStore
    private let calendar: Calendar

    /// - Parameters:
    ///   - store: The history files; default: the user's, shared with the CLI.
    ///   - calendar: Decides where a day starts (tests pin the time zone).
    public init(store: HistoryStore = HistoryStore(tool: "app"), calendar: Calendar = .current) {
        self.store = store
        self.calendar = calendar
        self.keepMonths = store.keepMonths
    }

    /// Reads the files again. A year of history is a few hundred lines, so
    /// this runs where it is called.
    /// - Parameter now: The moment the span ends at.
    public func reload(now: Date = Date()) {
        let since = span == .all ? nil : now.addingTimeInterval(-Double(span.rawValue) * 86_400)
        let yearAgo = now.addingTimeInterval(-Double(Span.year.rawValue) * 86_400)
        // One read: the wider of the two periods; the view's is cut from it.
        let page = store.read(since: since.map { min($0, yearAgo) })
        recent = page.records
        records = since.map { since in page.records.filter { $0.time >= since } } ?? page.records
        unreadableLines = page.unreadableLines
        keepMonths = store.keepMonths
        if let actionFilter, !actions.contains(actionFilter) { self.actionFilter = nil }
    }

    /// The actions that occur in what was read, sorted — the filter's choices.
    public var actions: [String] { Array(Set(records.map(\.action))).sorted() }

    /// The records the filters let through.
    public var filtered: [HistoryRecord] {
        records.filter {
            (actionFilter == nil || $0.action == actionFilter) && (outcomeFilter == nil || $0.outcome == outcomeFilter)
        }
    }

    /// The filtered records by day, newest day first.
    public var days: [Day] {
        var result: [Day] = []
        for record in filtered {
            let day = calendar.startOfDay(for: record.time)
            if result.last?.id == day {
                result[result.count - 1].records.append(record)
            } else {
                result.append(Day(id: day, records: [record]))
            }
        }
        return result
    }

    /// The record of a queue item's last run, when the history holds it —
    /// what the queue shows for an item whose result it no longer has in
    /// memory.
    ///
    /// A record counts only when it tells the same story as the item: the
    /// same action and entry, the same ending (done / failed / refused), and
    /// a time around the moment the item's run ended (`QueueItem.finishedAt`).
    /// Otherwise an older run of the same action would be shown for an item
    /// that was refused before it ever ran (review 2026-12-15).
    /// - Parameter item: The finished queue item.
    /// - Returns: The newest matching record of the last year.
    public func latest(for item: QueueItem) -> HistoryRecord? {
        guard let action = item.action.historyAction, let key = item.action.historyKey else { return nil }
        let wanted: HistoryOutcome
        switch item.status {
        case .done: wanted = .ok
        case .failed: wanted = .failed
        case .refused: wanted = .refused
        default: return nil
        }
        // No stamp, no run through an engine: nothing in the history is this item's.
        guard let finished = item.finishedAt else { return nil }
        return recent.first { record in
            guard record.action == action, record.outcome == wanted else { return false }
            // A run that never resolved its entry has no key; its target is what was asked for.
            guard record.key == key || (record.key == nil && record.target == key) else { return false }
            // Record and stamp are both written when the entry's run ends.
            return abs(record.time.timeIntervalSince(finished)) <= 120
        }
    }

    /// Leads the view to a record: selects it and lifts the filters that would hide it.
    public func show(_ record: HistoryRecord) {
        if !records.contains(where: { $0.id == record.id }) { span = .year; reload() }
        if let actionFilter, actionFilter != record.action { self.actionFilter = nil }
        if let outcomeFilter, outcomeFilter != record.outcome { self.outcomeFilter = nil }
        selection = record.id
    }

    /// The months a shorter retention would delete right now (oldest first).
    public func monthsRemoved(byKeeping months: Int) -> [String] {
        store.monthsRemoved(byKeeping: months)
    }

    /// Chooses how long the history is kept and drops what is older.
    /// - Parameter months: 0 keeps everything.
    /// - Returns: `nil`, or why the choice was not saved.
    @discardableResult
    public func setKeepMonths(_ months: Int) -> String? {
        let failure = store.setKeepMonths(months)
        reload()
        return failure
    }

    /// The folder the history files are in.
    public var directory: String { store.directory }
}

// MARK: - Words

/// History records in the app's language.
public enum HistoryText {
    /// The action as the app names it elsewhere.
    public static func action(_ action: String) -> String {
        switch action {
        case "disable": return String(localized: "Deaktivieren")
        case "enable": return String(localized: "Wieder aktivieren")
        case "remove": return String(localized: "Entfernen")
        case "leftovers": return String(localized: "Reste in die Quarantäne verschieben")
        case "quarantine-restore": return String(localized: "Aus der Quarantäne wiederherstellen")
        case "quarantine-purge": return String(localized: "Endgültig löschen")
        case "uninstall": return String(localized: "Paket deinstallieren")
        case "restore": return String(localized: "Sicherung zurückspielen")
        case "resetbtm": return String(localized: "Hintergrundaufgaben zurücksetzen")
        default: return action
        }
    }

    /// The outcome in one word.
    public static func outcome(_ outcome: HistoryOutcome) -> String {
        switch outcome {
        case .ok: return String(localized: "ausgeführt")
        case .failed: return String(localized: "fehlgeschlagen")
        case .refused: return String(localized: "verweigert")
        }
    }

    /// Who ran it.
    public static func tool(_ tool: String) -> String {
        switch tool {
        case "app": return String(localized: "LaunchKeeper (App)")
        case "helper": return String(localized: "LaunchKeeper (Hilfsprogramm, mit Administratorrechten)")
        case "cli": return String(localized: "Terminal (launchkeeper)")
        default: return tool
        }
    }

    /// The target without the kit's prefix, for the row title:
    /// `app:org.vim.MacVim` → `org.vim.MacVim`.
    public static func target(_ record: HistoryRecord) -> String {
        for prefix in ["app:", "pkg:", "quarantine:"] where record.target.hasPrefix(prefix) {
            return String(record.target.dropFirst(prefix.count))
        }
        return record.target
    }

    /// The retention as the Settings name it.
    public static func keep(_ months: Int) -> String {
        switch months {
        case 0: return String(localized: "unbegrenzt")
        case 1: return String(localized: "1 Monat")
        default: return String(localized: "\(months) Monate")
        }
    }
}
