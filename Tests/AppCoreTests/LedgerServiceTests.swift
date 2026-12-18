//
//  LedgerServiceTests.swift
//  AppCoreTests — the per-user ledger service as the app sees it: macOS's
//  registration (a fake), the files the service writes (a temp folder),
//  and what the Apps model takes from the kept ledger.
//

import XCTest
@testable import AppCore
import HelperShared
import LaunchKeeperKit

/// macOS's side, recorded.
@MainActor
private final class FakeControl: LedgerServiceControlling {
    var registration = LedgerServiceRegistration.off
    var calls: [String] = []
    var failure: Error?
    /// How many calls of `register()` fail before one works.
    var registerFailures = 0
    /// Called when `register()` worked — the service "starts".
    var onRegister: () -> Void = {}

    func register() throws {
        calls.append("register")
        if let failure { throw failure }
        if registerFailures > 0 {
            registerFailures -= 1
            throw NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "busy"])
        }
        registration = .on
        onRegister()
    }

    func unregister() async throws {
        calls.append("unregister")
        if let failure { throw failure }
        registration = .off
    }
}

@MainActor
final class LedgerServiceTests: XCTestCase {
    private var directory = ""
    private var clock = Date(timeIntervalSince1970: 1_800_000_000)
    private var alive = true
    private var pauses = 0

    override func setUp() async throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lk-service-\(UUID().uuidString)", isDirectory: true).path
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(atPath: directory)
    }

    private var store: LedgerStore { LedgerStore(directory: directory) }

    private func model(_ control: FakeControl?) -> LedgerServiceModel {
        LedgerServiceModel(control: control, store: store, isAlive: { [unowned self] _ in self.alive },
                           pause: { [unowned self] _ in self.pauses += 1 })
    }

    private func writeStatus(version: String = AgentIdentity.version, age: TimeInterval = 0, pid: Int32 = 4711) {
        store.save(LedgerAgentStatus(pid: pid, version: version, started: clock.addingTimeInterval(-3600),
                                     heartbeat: clock.addingTimeInterval(-age), watchedFolders: 20,
                                     fullDiskAccess: "denied"))
    }

    func testWithoutAControlThereIsNoService() {
        XCTAssertEqual(model(nil).condition, .unavailable)
    }

    func testOffUntilTurnedOn() async {
        let control = FakeControl()
        let model = model(control)
        XCTAssertEqual(model.condition, .off)
        XCTAssertFalse(model.isOn)
        await model.set(true)
        XCTAssertEqual(control.calls, ["register"])
        XCTAssertTrue(model.isOn)
        XCTAssertEqual(model.condition, .silent, "registered, but no process yet")
    }

    func testRunningWhenTheStatusIsFreshAndCurrent() {
        let control = FakeControl()
        control.registration = .on
        writeStatus()
        XCTAssertEqual(model(control).condition, .running)
    }

    func testOldStatusOfALiveProcessIsNotSilence() {
        let control = FakeControl()
        control.registration = .on
        writeStatus(age: 8 * 3600)
        // The Mac slept: no heartbeat, but the process is there.
        XCTAssertEqual(model(control).condition, .running)
    }

    func testFreshStatusOfADeadProcessIsSilence() {
        let control = FakeControl()
        control.registration = .on
        writeStatus(age: 5)
        alive = false
        // It crashed a moment ago: the file is young, the process is gone.
        XCTAssertEqual(model(control).condition, .silent)
    }

    func testStatusOfTheTerminalWatchIsNotTheServices() {
        let control = FakeControl()
        control.registration = .on
        store.save(LedgerAgentStatus(pid: 4711, version: "0.18.0", started: clock, heartbeat: clock,
                                     watchedFolders: 20, fullDiskAccess: "granted"), of: .terminal)
        let model = model(control)
        XCTAssertEqual(model.condition, .silent, "`launchkeeper ledger watch` is not the app's service")
        writeStatus()
        model.refresh()
        XCTAssertEqual(model.condition, .running, "and it does not make the service look outdated")
    }

    func testRestartTriesToRegisterAgain() async {
        let control = FakeControl()
        control.registration = .on
        writeStatus(version: "0.0.9")
        control.registerFailures = 2
        control.onRegister = { [unowned self] in self.writeStatus(pid: 4712) }
        let model = model(control)
        await model.restart()
        XCTAssertEqual(control.calls, ["unregister", "register", "register", "register"])
        XCTAssertEqual(model.condition, .running, "the view shows the new process, not what the old one left")
        XCTAssertEqual(model.status?.pid, 4712)
        XCTAssertFalse(model.restartFailed)
        XCTAssertNil(model.lastError)
    }

    func testRestartThatCannotRegisterIsAProblemNotAnOffSwitch() async {
        let control = FakeControl()
        control.registration = .on
        writeStatus(version: "0.0.9")
        control.registerFailures = 99
        let model = model(control)
        await model.restart()
        XCTAssertEqual(model.condition, .off)
        XCTAssertTrue(model.restartFailed)
        XCTAssertEqual(model.lastError, "busy")
        var input = OverviewInput()
        input.ledgerService = model.condition
        input.ledgerRestartFailed = model.restartFailed
        XCTAssertEqual(OverviewSummary.build(from: input).state.first { $0.kind == .ledgerService }?.weight, .problem)
        // Turning it on by hand clears it.
        control.registerFailures = 0
        await model.set(true)
        XCTAssertFalse(model.restartFailed)
    }

    func testRestartDoesNotTakeTheOldProcessForTheNewOne() async {
        let control = FakeControl()
        control.registration = .on
        // Same version, and the old process has not gone yet: its status still lies there.
        writeStatus()
        let model = model(control)
        await model.restart()
        XCTAssertEqual(pauses, Int(LedgerServiceModel.startupWait), "it waited for another process, in vain")
    }

    func testTurningOnWaitsForTheProcess() async {
        let control = FakeControl()
        control.onRegister = { [unowned self] in self.writeStatus() }
        let model = model(control)
        await model.set(true)
        XCTAssertEqual(model.condition, .running)
        XCTAssertEqual(pauses, 0)
    }

    func testRestartWaitsForTheNewProcessOnlySoLong() async {
        let control = FakeControl()
        control.registration = .on
        writeStatus(version: "0.0.9")
        let model = model(control)
        await model.restart()
        XCTAssertEqual(pauses, Int(LedgerServiceModel.startupWait))
        XCTAssertEqual(model.condition, .outdated(running: "0.0.9"), "nothing new was heard — say so")
    }

    func testOlderVersionIsOutdatedAndRestarted() async {
        let control = FakeControl()
        control.registration = .on
        writeStatus(version: "0.0.9")
        let model = model(control)
        XCTAssertEqual(model.condition, .outdated(running: "0.0.9"))
        await model.restartIfOutdated()
        XCTAssertEqual(control.calls, ["unregister", "register"])
    }

    func testCurrentVersionIsNotRestarted() async {
        let control = FakeControl()
        control.registration = .on
        writeStatus()
        let model = model(control)
        await model.restartIfOutdated()
        XCTAssertEqual(control.calls, [])
    }

    func testNeedsApprovalCountsAsOn() {
        let control = FakeControl()
        control.registration = .needsApproval
        let model = model(control)
        XCTAssertEqual(model.condition, .needsApproval)
        XCTAssertTrue(model.isOn, "the switch shows on — the user turned it on, macOS holds it back")
    }

    func testFailureIsShownAndTheStateStays() async {
        struct Refused: LocalizedError { var errorDescription: String? { "refused" } }
        let control = FakeControl()
        control.failure = Refused()
        let model = model(control)
        await model.set(true)
        XCTAssertEqual(model.lastError, "refused")
        XCTAssertEqual(model.condition, .off)
    }

    func testOverviewTileFollowsTheService() {
        var input = OverviewInput()
        input.ledgerService = .unavailable
        XCTAssertNil(OverviewSummary.build(from: input).state.first { $0.kind == .ledgerService })
        input.ledgerService = .off
        XCTAssertEqual(OverviewSummary.build(from: input).state.first { $0.kind == .ledgerService }?.weight, .neutral)
        input.ledgerService = .needsApproval
        XCTAssertEqual(OverviewSummary.build(from: input).state.first { $0.kind == .ledgerService }?.weight, .problem)
        input.ledgerService = .running
        let tile = OverviewSummary.build(from: input).state.first { $0.kind == .ledgerService }
        XCTAssertEqual(tile?.weight, .good)
        XCTAssertEqual(tile?.destination, .view(.apps))
    }
}

/// What the Apps model takes from the kept ledger.
@MainActor
final class AppsModelRecordsTests: XCTestCase {
    private let day = Date(timeIntervalSince1970: 1_800_000_000)

    private func record(_ app: AppIdentity, removed: Bool = false, gone: Bool = false) -> AppLedgerRecord {
        let entry = LedgerEntry(path: "/Users/alice/Library/Preferences/\(app.bundleIdentifier).plist",
                                kind: "preferences", rule: .exactIdentifier, detail: "", firstSeen: day)
        return AppLedgerRecord(app: app, firstSeen: day, sawInstall: false, removedSince: removed ? day : nil,
                               entries: [LedgerRecordEntry(entry: entry, initial: false, goneSince: gone ? day : nil)])
    }

    private func model(records: [AppLedgerRecord], apps: [AppIdentity] = [AppsModelTests.alpha]) -> AppsModel {
        var sources = AppsModelTests.sources(apps: apps)
        sources.records = { records }
        return AppsModel(sources: sources)
    }

    func testInstalledAppFindsItsRecordAndTheEntrysDate() async {
        let model = model(records: [record(AppsModelTests.alpha)])
        await model.reload()
        XCTAssertEqual(model.records[AppsModelTests.alpha.path]?.firstSeen, day)
        let path = "/Users/alice/Library/Preferences/com.vendor.alpha.plist"
        XCTAssertEqual(model.recorded(path, of: AppsModelTests.alpha.path)?.entry.firstSeen, day)
        XCTAssertNil(model.recorded("/elsewhere", of: AppsModelTests.alpha.path))
        XCTAssertTrue(model.removed.isEmpty)
    }

    func testRemovedAppWithSomethingLeftIsListed() async {
        let gone = AppIdentity(bundleIdentifier: "com.gone.app", name: "Gone", path: "/Applications/Gone.app")
        let model = model(records: [record(gone, removed: true)])
        await model.reload()
        XCTAssertEqual(model.removed.map(\.app.name), ["Gone"])
        XCTAssertNotNil(model.removedRecord(for: AppsModel.removedID(model.removed[0])))
        model.search = "nothing"
        XCTAssertTrue(model.removedRows.isEmpty)
        XCTAssertNotNil(model.removedRecord(for: AppsModel.removedID(model.removed[0])), "the search hides the row, not the detail")
        model.search = "com.gone"
        XCTAssertEqual(model.removedRows.count, 1)
    }

    func testRemovedAppWithNothingLeftOrInstalledAgainIsNotListed() async {
        let gone = AppIdentity(bundleIdentifier: "com.gone.app", name: "Gone", path: "/Applications/Gone.app")
        let model = model(records: [record(gone, removed: true, gone: true),
                                    record(AppsModelTests.alpha, removed: true)])
        await model.reload()
        XCTAssertTrue(model.removed.isEmpty)
    }

    func testAnotherAppAtTheSamePathDoesNotInheritTheRecord() async {
        // The ledger knows "com.old.alpha" at the path where "com.vendor.alpha" is installed now.
        let old = AppIdentity(bundleIdentifier: "com.old.alpha", name: "Alpha", path: AppsModelTests.alpha.path)
        let model = model(records: [record(old), record(old, removed: true)])
        await model.reload()
        XCTAssertNil(model.records[AppsModelTests.alpha.path], "same place, another app: not its dates")
        XCTAssertEqual(model.removed.map(\.app.bundleIdentifier), ["com.old.alpha"],
                       "the old app is gone, whatever lies at its path now")
    }

    func testWithoutAKeptLedgerNothingChanges() async {
        let model = model(records: [])
        await model.reload()
        XCTAssertTrue(model.records.isEmpty)
        XCTAssertTrue(model.removed.isEmpty)
        XCTAssertEqual(model.installed.count, 1)
    }
}
