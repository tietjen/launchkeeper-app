import XCTest
@testable import AppCore
import LaunchKeeperKit

/// v2 Phase 2: the history — who writes it, what counts as a run, and how
/// the view model slices it.
@MainActor
final class HistoryModelTests: XCTestCase {
    private var base = ""
    private let fm = FileManager.default

    override func setUp() async throws {
        base = fm.temporaryDirectory.appendingPathComponent("lk-app-history-\(UUID().uuidString)", isDirectory: true).path
    }

    override func tearDown() async throws {
        try? fm.removeItem(atPath: base)
    }

    private func store(_ tool: String) -> HistoryStore { HistoryStore(directory: base, tool: tool) }

    private func date(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    private var utc: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }

    // MARK: - who writes

    func testWhatTheHelperRanIsRecordedByTheAppOncePerRequest() {
        let helper = StubBatch()
        let disable = ActionRequest.remediation(operation: "disable", key: "launchd:system/com.vendor.a")
        let working = ActionRequest.remediation(operation: Controllability.removeWorking, key: "launchd:system/com.vendor.b")
        let uninstall = ActionRequest.uninstall(package: "com.vendor.pkg")
        let purge = ActionRequest.purge(quarantine: "2026-12-01-x", system: true)
        helper.failures[uninstall] = "pkgutil: no such package"
        helper.undo[working] = "launchkeeper quarantine restore 2026-12-15-remove-b && launchkeeper enable com.vendor.b"
        let recording = RecordingBatchPerformer(helper, store: store("helper"))

        // A plan is no run.
        _ = recording.performBatch([disable], apply: false, shouldContinue: { true }, progress: { _, _ in })
        XCTAssertTrue(store("helper").read().records.isEmpty)

        _ = recording.performBatch([disable, working, uninstall, purge], apply: true,
                                   shouldContinue: { true }, progress: { _, _ in })
        let records = store("helper").read().records.reversed().map { $0 }
        XCTAssertEqual(records.map(\.action), ["disable", "remove", "uninstall", "quarantine-purge"])
        XCTAssertEqual(records.map(\.outcome), [.ok, .ok, .failed, .ok])
        XCTAssertEqual(records.map(\.key), ["launchd:system/com.vendor.a", "launchd:system/com.vendor.b",
                                            "pkg:com.vendor.pkg", "quarantine:2026-12-01-x"])
        XCTAssertEqual(records.map(\.quarantine), [nil, "2026-12-15-remove-b", nil, "2026-12-01-x"])
        XCTAssertEqual(records[2].detail, "pkgutil: no such package")
        XCTAssertEqual(Set(records.map(\.tool)), ["helper"])
    }

    func testACancelledAuthenticationIsNoRun() {
        let helper = StubBatch()
        helper.denyAuthorization = true
        let recording = RecordingBatchPerformer(helper, store: store("helper"))
        _ = recording.performBatch([.uninstall(package: "com.vendor.pkg")], apply: true,
                                   shouldContinue: { true }, progress: { _, _ in })
        XCTAssertTrue(store("helper").read().records.isEmpty)
        XCTAssertFalse(fm.fileExists(atPath: base))
    }

    func testASingleHelperActionIsRecordedAndAPlanIsNot() {
        let stub = StubPerformer(
            planned: ActionOutcome(state: .planned, steps: [], messages: [], undo: nil),
            executed: ActionOutcome(state: .refused("preflight: needs root"), steps: [], messages: [], undo: nil))
        let recording = RecordingPerformer(stub, store: store("helper"))
        let request = ActionRequest.restore(quarantine: "2026-12-01-x")
        _ = recording.perform(request, apply: false)
        XCTAssertTrue(store("helper").read().records.isEmpty)
        _ = recording.perform(request, apply: true)
        let records = store("helper").read().records
        XCTAssertEqual(records.map(\.outcome), [.refused])
        XCTAssertEqual(records.first?.quarantine, "2026-12-01-x")
        // By hand is nothing LaunchKeeper ran.
        _ = recording.perform(.manual(key: "k"), apply: true)
        XCTAssertEqual(store("helper").read().records.count, 1)
    }

    func testTheQuarantineNameComesFromTheUndoHintOnlyWhenItNamesOne() {
        let remove = ActionRequest.remediation(operation: "remove", key: "k")
        XCTAssertEqual(HistoryRecording.quarantine(of: remove, undo: "launchkeeper quarantine restore 2026-12-15-a"), "2026-12-15-a")
        XCTAssertEqual(HistoryRecording.quarantine(of: remove, undo: "launchkeeper quarantine restore '2026 x' && y"), "2026")
        XCTAssertNil(HistoryRecording.quarantine(of: remove, undo: "launchkeeper quarantine restore <the new quarantine entry>"))
        XCTAssertNil(HistoryRecording.quarantine(of: remove, undo: "launchkeeper enable k"))
        XCTAssertNil(HistoryRecording.quarantine(of: remove, undo: nil))
    }

    func testTheAppsOwnEngineWritesOnlyWhenGivenAHistory() {
        let presence: @Sendable () -> AppPresenceSources = {
            AppPresenceSources(installed: [], launchServices: { _ in nil }, spotlight: { _ in nil })
        }
        let with = EnginePerformer(btmCache: nil, presence: presence,
                                   runner: ScriptedCommandRunner(responses: [:]), history: store("app"))
        _ = with.perform(.restore(quarantine: "no-such-entry"), apply: false)
        XCTAssertTrue(store("app").read().records.isEmpty, "a plan is no history")
        _ = with.perform(.restore(quarantine: "no-such-entry"), apply: true)
        let records = store("app").read().records
        XCTAssertEqual(records.map(\.action), ["quarantine-restore"])
        XCTAssertEqual(records.first?.outcome, .refused)
        XCTAssertEqual(records.first?.key, ActionRequest.restore(quarantine: "no-such-entry").historyKey)
        XCTAssertEqual(records.first?.tool, "app")

        // The default performer (tests, previews) writes nowhere.
        let without = EnginePerformer(btmCache: nil, presence: presence, runner: ScriptedCommandRunner(responses: [:]))
        _ = without.perform(.restore(quarantine: "no-such-entry"), apply: true)
        XCTAssertEqual(store("app").read().records.count, 1)
    }

    // MARK: - the view model

    func testRecordsAreGroupedByDayFilteredAndFoundAgainByRequest() {
        let cli = store("cli"), app = store("app")
        cli.record(action: "disable", target: "gui/501/a", status: .appliedOk, apply: true, key: "launchd:gui/a",
                   time: date("2026-12-10T09:00:00Z"))
        app.record(action: "leftovers", target: "app:org.x", status: .appliedFailed("mv"), apply: true,
                   quarantine: "q1", key: "app:org.x", time: date("2026-12-12T09:00:00Z"))
        app.record(action: "leftovers", target: "app:org.x", status: .appliedOk, apply: true,
                   quarantine: "q2", key: "app:org.x", time: date("2026-12-12T18:00:00Z"))
        cli.record(action: "disable", target: "gui/501/b", status: .refused("gate"), apply: true,
                   time: date("2026-10-01T09:00:00Z"))

        let model = HistoryModel(store: app, calendar: utc)
        model.reload(now: date("2026-12-14T12:00:00Z"))
        XCTAssertEqual(model.records.count, 3, "30 days: October is outside")
        XCTAssertEqual(model.days.map(\.id), [date("2026-12-12T00:00:00Z"), date("2026-12-10T00:00:00Z")])
        XCTAssertEqual(model.days[0].records.map(\.quarantine), ["q2", "q1"], "newest first within the day")
        XCTAssertEqual(model.actions, ["disable", "leftovers"])

        model.outcomeFilter = .failed
        XCTAssertEqual(model.filtered.map(\.quarantine), ["q1"])
        model.outcomeFilter = nil
        model.actionFilter = "disable"
        XCTAssertEqual(model.days.count, 1)

        // A wider span brings October back; a filter whose action is gone is dropped.
        model.span = .quarter
        model.reload(now: date("2026-12-14T12:00:00Z"))
        XCTAssertEqual(model.filtered.count, 2)
        model.actionFilter = "leftovers"
        model.span = .week
        model.reload(now: date("2026-12-20T12:00:00Z"))
        XCTAssertTrue(model.records.isEmpty)
        XCTAssertNil(model.actionFilter)
    }

    private func item(_ action: ActionRequest, _ status: QueueItem.Status, finished: String?) -> QueueItem {
        var item = QueueItem(target: .entry(key: "k"), title: "t", origin: "o", action: action)
        item.status = status
        item.finishedAt = finished.map(date)
        return item
    }

    func testAQueueItemFindsTheRecordOfItsOwnRunOnly() {
        let app = store("app")
        let leftovers = ActionRequest.leftovers(bundleID: "org.x")
        let disable = ActionRequest.remediation(operation: "disable", key: "launchd:gui/a")
        // Last week: ran fine. Today: failed. And a refusal that never resolved its entry.
        app.record(action: "leftovers", target: "app:org.x", status: .appliedOk, apply: true,
                   quarantine: "old", key: "app:org.x", time: date("2026-12-05T09:00:00Z"))
        app.record(action: "leftovers", target: "app:org.x", status: .appliedFailed("mv"), apply: true,
                   quarantine: "new", key: "app:org.x", time: date("2026-12-12T09:00:05Z"))
        app.record(action: "disable", target: "launchd:gui/a", status: .refused("no match: launchd:gui/a"), apply: true,
                   time: date("2026-12-12T09:00:07Z"))

        let model = HistoryModel(store: app, calendar: utc)
        // The view looks at one week only; the queue's lookup must not care.
        model.span = .week
        model.reload(now: date("2026-12-14T12:00:00Z"))
        XCTAssertEqual(model.records.count, 2)

        XCTAssertEqual(model.latest(for: item(leftovers, .failed("mv"), finished: "2026-12-12T09:00:06Z"))?.quarantine, "new")
        XCTAssertEqual(model.latest(for: item(leftovers, .done, finished: "2026-12-05T09:00:01Z"))?.quarantine, "old",
                       "older than the view's week, still found")
        // Refused before any engine ran (no stamp): last week's success is not its result.
        XCTAssertNil(model.latest(for: item(leftovers, .refused("preflight: needs Full Disk Access"), finished: nil)))
        // Same ending, but another run's time.
        XCTAssertNil(model.latest(for: item(leftovers, .done, finished: "2026-12-12T09:00:06Z")))
        XCTAssertNil(model.latest(for: item(leftovers, .failed("mv"), finished: "2026-12-12T11:00:00Z")))
        // A record without a key is found by its target.
        XCTAssertEqual(model.latest(for: item(disable, .refused("no match"), finished: "2026-12-12T09:00:07Z"))?.detail,
                       "no match: launchd:gui/a")
        // Open, planned and by-hand items have no result.
        XCTAssertNil(model.latest(for: item(leftovers, .pending, finished: "2026-12-12T09:00:06Z")))
        XCTAssertNil(model.latest(for: item(.manual(key: "k"), .manual(done: true), finished: "2026-12-12T09:00:06Z")))

        // Leading the view to a record widens the period and lifts hiding filters.
        let old = model.latest(for: item(leftovers, .done, finished: "2026-12-05T09:00:01Z"))!
        model.outcomeFilter = .failed
        model.show(old)
        XCTAssertEqual(model.selection, old.id)
        XCTAssertNil(model.outcomeFilter)
        XCTAssertTrue(model.filtered.contains { $0.id == old.id })
    }

    func testAHelperBatchIsRecordedEntryByEntryAndNeverTwice() {
        /// Reports the first entry as done, then answers the whole batch as failed (a broken connection).
        final class Breaking: BatchPerforming, @unchecked Sendable {
            func performBatch(_ requests: [ActionRequest], apply: Bool, shouldContinue: @escaping @Sendable () -> Bool,
                              progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome] {
                progress(0, ActionOutcome(state: .done, steps: [], messages: [], undo: nil))
                var stopped = ActionOutcome(state: .refused("stopped before this entry"), steps: [], messages: [], undo: nil)
                stopped.authorizationDenied = false
                return requests.enumerated().map { index, _ in
                    index == 2 ? stopped
                        : ActionOutcome(state: .failed("helper not reachable"), steps: [], messages: [], undo: nil)
                }
            }
        }
        let requests: [ActionRequest] = [.uninstall(package: "a"), .uninstall(package: "b"), .uninstall(package: "c")]
        _ = RecordingBatchPerformer(Breaking(), store: store("helper"))
            .performBatch(requests, apply: true, shouldContinue: { true }, progress: { _, _ in })
        let records = store("helper").read().records
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: records.map { ($0.key ?? "", $0.outcome) }),
                       ["pkg:a": .ok, "pkg:b": .failed],
                       "a ran and stays done; b's end is unknown; c was never reached")
    }

    func testAQueueRunStampsItsItemsOnceAndARetryClearsTheStamp() async {
        let local = StubBatch()
        let ok = QueueItem(target: .entry(key: "a"), title: "a", origin: "o", action: .remediation(operation: "disable", key: "a"))
        let bad = QueueItem(target: .entry(key: "b"), title: "b", origin: "o", action: .remediation(operation: "disable", key: "b"))
        let blocked = QueueItem(target: .entry(key: "c"), title: "c", origin: "o", action: .remediation(operation: "disable", key: "c"))
        local.failures[bad.action] = "launchctl: failed"
        local.plans[blocked.action] = (admin: false, refused: "gate")
        let queue = QueueModel(local: local, storeURL: nil)
        queue.now = { self.date("2026-12-12T09:00:00Z") }
        queue.add([ok, bad, blocked])
        await queue.execute()
        XCTAssertEqual(queue.items.map(\.finishedAt), [date("2026-12-12T09:00:00Z"), date("2026-12-12T09:00:00Z"), nil],
                       "a refusal at planning never ran")
        queue.now = { self.date("2026-12-13T09:00:00Z") }
        queue.retryProblems()
        XCTAssertEqual(queue.items.map(\.finishedAt), [date("2026-12-12T09:00:00Z"), nil, nil])
    }

    func testNoTestOfThisSuiteWroteARealHistory() {
        // The default performer and the default model must stay read-only
        // towards the user's home (review 2026-12-15).
        let real = LaunchKeeperPaths.history(home: NSHomeDirectory())
        let existed = fm.fileExists(atPath: real)
        let performer = EnginePerformer(btmCache: nil, presence: {
            AppPresenceSources(installed: [], launchServices: { _ in nil }, spotlight: { _ in nil })
        }, runner: ScriptedCommandRunner(responses: [:]))
        _ = performer.perform(.restore(quarantine: "no-such-entry"), apply: true)
        HistoryModel().reload()
        XCTAssertEqual(fm.fileExists(atPath: real), existed)
    }

    func testARunThatNeverReachedTheHelperIsARefusal() {
        var never = ActionOutcome(state: .failed("keine Autorisierung möglich"), steps: [], messages: [], undo: nil)
        never.neverStarted = true
        HistoryRecording.record(.uninstall(package: "a"), outcome: never, in: store("helper"))
        XCTAssertEqual(store("helper").read().records.map(\.outcome), [.refused])
    }

    func testTheRetentionIsSharedWithTheCLI() {
        let model = HistoryModel(store: store("app"), calendar: utc)
        XCTAssertEqual(model.keepMonths, HistoryStore.defaultKeepMonths)
        XCTAssertNil(model.setKeepMonths(6))
        XCTAssertEqual(model.keepMonths, 6)
        XCTAssertEqual(store("cli").keepMonths, 6)
        XCTAssertNotNil(model.setKeepMonths(-3))
        XCTAssertEqual(model.keepMonths, 6)
        XCTAssertEqual(HistoryText.keep(1), String(localized: "1 Monat"))
        XCTAssertTrue(model.monthsRemoved(byKeeping: 1).isEmpty, "an empty history loses nothing")
    }

    func testEveryActionAndOutcomeHasWords() {
        for action in ["disable", "enable", "remove", "leftovers", "quarantine-restore", "quarantine-purge",
                       "uninstall", "restore", "resetbtm"] {
            XCTAssertNotEqual(HistoryText.action(action), action)
        }
        XCTAssertEqual(HistoryText.action("something-new"), "something-new")
        let record = HistoryRecord(tool: "cli", action: "leftovers", target: "app:org.x", outcome: .ok)
        XCTAssertEqual(HistoryText.target(record), "org.x")
        XCTAssertEqual(Set(HistoryOutcome.allCases.map(HistoryText.outcome)).count, 3)
    }
}
