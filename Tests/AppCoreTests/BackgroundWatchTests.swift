//
//  BackgroundWatchTests.swift
//  AppCoreTests — the service's autostart watch as the app sees it: the
//  switches it writes, the states it shows, and what the app tells the
//  service about itself. Everything in a temp directory.
//

import XCTest
import LaunchKeeperKit
@testable import AppCore

@MainActor
final class BackgroundWatchTests: XCTestCase {
    private var directory = ""
    private var alive = true
    private let date = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("lk-bgwatch-\(UUID().uuidString)", isDirectory: true).path
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(atPath: directory)
    }

    private var store: AutostartWatchStore { AutostartWatchStore(directory: directory + "/watch") }

    private func model() -> BackgroundWatchModel {
        BackgroundWatchModel(store: store, isAlive: { [unowned self] _ in self.alive })
    }

    private func status(enabled: Bool = true, lastCheck: Date? = nil, skip: String? = nil,
                        deferring: Bool = false) -> AutostartWatchStatus {
        AutostartWatchStatus(pid: 1, version: "0.2.0", started: date, heartbeat: date, enabled: enabled,
                             fileEvents: true, lastCheck: lastCheck, lastSkip: skip, deferring: deferring)
    }

    func testOffUntilTheUserTurnsItOn() {
        let model = model()
        XCTAssertEqual(model.condition, .off)
        XCTAssertFalse(FileManager.default.fileExists(atPath: directory), "reading writes nothing")
        model.setBackground(true)
        XCTAssertNil(model.lastError)
        XCTAssertTrue(store.settings().background)
        XCTAssertEqual(model.condition, .noService, "the switch is on, but no service said anything yet")
    }

    func testStatesFollowTheServicesStatus() {
        let model = model()
        model.setBackground(true)
        store.save(status(enabled: false))
        model.refresh()
        XCTAssertEqual(model.condition, .starting, "the service has not read the switch yet")
        store.save(status())
        model.refresh()
        XCTAssertEqual(model.condition, .starting, "no check yet")
        store.save(status(lastCheck: date))
        model.refresh()
        XCTAssertEqual(model.condition, .watching)
        store.save(status(lastCheck: date, deferring: true))
        model.refresh()
        XCTAssertEqual(model.condition, .following)
        store.save(status(lastCheck: date, skip: "scan incomplete (pluginkit) — not compared"))
        model.refresh()
        XCTAssertEqual(model.condition, .skipped("scan incomplete (pluginkit) — not compared"))
    }

    func testAStatusOfADeadServiceIsNoService() {
        let model = model()
        model.setBackground(true)
        store.save(status(lastCheck: date))
        alive = false
        model.refresh()
        XCTAssertEqual(model.condition, .noService, "a status file outlives a crash")
    }

    func testTurningOffForgetsTheReference() {
        let model = model()
        model.setBackground(true)
        store.save(AutostartBaseline(tool: "t", scope: AutostartWatch.scope, taken: date, checked: date, items: []))
        model.setBackground(false)
        XCTAssertNil(store.baseline(), "what changes while nobody watches is not news later")
        XCTAssertEqual(model.condition, .off)

        model.setBackground(true)
        store.save(AutostartBaseline(tool: "t", scope: AutostartWatch.scope, taken: date, checked: date, items: []))
        model.serviceTurnedOff()
        XCTAssertNil(store.baseline(), "the same when the service itself goes")
        XCTAssertTrue(store.settings().background, "the switch stays as the user left it")
    }

    func testNotifySwitchIsCarriedOverWithoutTouchingTheOther() {
        let model = model()
        model.setBackground(true)
        model.setNotify(false)
        XCTAssertEqual(store.settings(), AutostartWatchSettings(background: true, notify: false))
        model.setNotify(true)
        XCTAssertEqual(store.settings(), AutostartWatchSettings(background: true, notify: true))
    }

    // MARK: What the app says about itself

    private func watch(log: String? = nil) -> WatchModel {
        let inventory = InventoryStore(scanner: { _ in ScanReport(items: [], uncorrelated: [], warnings: []) })
        return WatchModel(store: inventory, logPath: log, presence: store, now: { [date] in date })
    }

    func testTheAppSaysWhetherItsWatchRunsAndWhenItActs() {
        let watch = watch()
        var presence = store.appPresence()
        XCTAssertEqual(presence?.pid, getpid())
        XCTAssertEqual(presence?.watching, false)

        watch.start(interval: nil, fileEvents: false)
        XCTAssertEqual(store.appPresence()?.watching, true)
        // Review B1: on, but nothing seen yet — the service must not step back for that.
        XCTAssertNil(store.appPresence()?.baselineTaken)
        watch.observe(ScanReport(items: [], uncorrelated: [], warnings: []), reason: .launch)
        XCTAssertEqual(store.appPresence()?.baselineTaken, date, "the first complete scan is the reference")

        watch.ownActionStarted()
        XCTAssertEqual(store.appPresence()?.actionsActive, 1)
        watch.ownActionFinished()
        presence = store.appPresence()
        XCTAssertEqual(presence?.actionsActive, 0)
        XCTAssertEqual(presence?.lastActionEnd, date)

        watch.stop()
        XCTAssertEqual(store.appPresence()?.watching, false)
        XCTAssertNil(store.appPresence()?.baselineTaken, "a stopped watch has no reference")
        watch.retirePresence()
        XCTAssertNil(store.appPresence(), "quitting takes the app's word away")
    }

    func testWhatTheServiceLoggedShowsUpWithoutDisturbingWhatIsListed() throws {
        let log = directory + "/watch.log"
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        func event(_ key: String, at stamp: String) -> WatchEvent {
            WatchEvent(timestamp: stamp, kind: .added, key: key, displayName: key, changes: [], trigger: "start")
        }
        XCTAssertTrue(WatchEventLog(path: log).append(event("com.vendor.first", at: "2027-01-14T08:00:00Z")))
        let watch = watch(log: log)
        XCTAssertEqual(watch.records.map(\.event.key), ["com.vendor.first"])
        let kept = watch.records[0].id

        // The service notes something while the app's window is in the background.
        XCTAssertTrue(WatchEventLog(path: log).append(event("com.vendor.second", at: "2027-01-15T07:00:00Z")))
        watch.mergeHistory()
        XCTAssertEqual(watch.records.map(\.event.key), ["com.vendor.second", "com.vendor.first"], "newest first")
        XCTAssertEqual(watch.records[1].id, kept, "a listed record keeps its identity")
        watch.mergeHistory()
        XCTAssertEqual(watch.records.count, 2, "nothing is taken in twice")

        // Review S6: a cleared list stays cleared; only what comes later shows up.
        watch.clearHistory()
        watch.mergeHistory()
        XCTAssertTrue(watch.records.isEmpty)
        XCTAssertTrue(WatchEventLog(path: log).append(event("com.vendor.third", at: "2027-02-01T09:00:00Z")))
        watch.mergeHistory()
        XCTAssertEqual(watch.records.map(\.event.key), ["com.vendor.third"])
    }
}
