//
//  OverviewTests.swift
//  AppCoreTests — the start page: what becomes a tile, and "new since last
//  look" across scans. Everything on disk lives in a temporary folder.
//

import XCTest
import LaunchKeeperKit
@testable import AppCore

@MainActor
final class OverviewTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("lk-overview-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func item(_ key: String, path: String? = nil, orphaned: Bool = false) -> BackgroundItem {
        BackgroundItem(key: key, displayName: key, type: .launchAgentUser,
                       path: path ?? "/Users/alice/Library/LaunchAgents/\(key).plist",
                       label: key, domain: .user, orphaned: orphaned, category: .launchItems)
    }

    private func report(_ keys: [String], incomplete: [String] = []) -> ScanReport {
        var report = ScanReport(items: keys.map { item($0) }, uncorrelated: [], warnings: [])
        report.incompleteLayers = incomplete
        return report
    }

    private var ledger: SeenLedger { SeenLedger(url: folder.appendingPathComponent("sub/seen.json")) }

    private func store() -> InventoryStore {
        InventoryStore(scanner: { _ in ScanReport(items: [], uncorrelated: [], warnings: []) }, seen: ledger)
    }

    // MARK: New since last look

    func testFirstScanOnlySetsTheStartingPoint() {
        let store = store()
        store.apply(report(["a", "b"]))
        XCTAssertTrue(store.recentKeys.isEmpty, "a fresh install must not call the whole Mac new")
        XCTAssertEqual(ledger.load()?.keys, ["a", "b"])
        XCTAssertNotNil(store.seenSince)
    }

    func testLaterEntriesAreNewUntilMarkedSeenAndSurviveARelaunch() {
        let first = store()
        first.apply(report(["a", "b"]))
        first.apply(report(["a", "b", "c"]))
        XCTAssertEqual(first.recentKeys, ["c"])
        XCTAssertEqual(first.recentCount, 1)
        first.selection = .recent
        XCTAssertEqual(first.visibleRows.map(\.id), ["c"])

        // A new launch reads the same ledger: "c" is still new.
        let second = store()
        second.apply(report(["a", "b", "c"]))
        XCTAssertEqual(second.recentKeys, ["c"])

        second.markAllSeen()
        XCTAssertTrue(second.recentKeys.isEmpty)
        second.apply(report(["a", "b", "c"]))
        XCTAssertTrue(second.recentKeys.isEmpty)
        XCTAssertEqual(ledger.load()?.keys, ["a", "b", "c"])
    }

    func testAnEntryThatLeavesAndComesBackIsNotNewBeforeMarking() {
        let store = store()
        store.apply(report(["a", "b"]))
        store.apply(report(["a"]))
        store.apply(report(["a", "b"]))
        XCTAssertTrue(store.recentKeys.isEmpty, "the ledger only moves when the user marks as seen")
    }

    func testIncompleteFirstScanDoesNotStartTheLedger() {
        let store = store()
        store.apply(report(["a"], incomplete: ["btm"]))
        XCTAssertNil(ledger.load(), "the missing source's entries would all be new with the next scan")
        XCTAssertTrue(store.recentKeys.isEmpty)
        store.apply(report(["a", "b"]))
        XCTAssertTrue(store.recentKeys.isEmpty)
        XCTAssertEqual(ledger.load()?.keys, ["a", "b"])
    }

    func testMarkingSeenAfterAnIncompleteScanKeepsWhatWasKnown() {
        let store = store()
        store.apply(report(["a", "b"]))
        store.apply(report(["a", "c"], incomplete: ["btm"]))   // "b" comes from the source that did not answer
        XCTAssertEqual(store.recentKeys, ["c"])
        store.markAllSeen()
        store.apply(report(["a", "b", "c"]))
        XCTAssertTrue(store.recentKeys.isEmpty, "b was seen before and must not come back as new")
    }

    func testAListenerThatStopsAndStartsAgainIsNotNewEveryTime() {
        let store = store()
        store.apply(report(["a", "net:/usr/local/bin/x"]))
        store.apply(report(["a", "b"]))            // x is not running
        store.markAllSeen()
        store.apply(report(["a", "b", "net:/usr/local/bin/x"]))
        XCTAssertTrue(store.recentKeys.isEmpty, "a listener is listed only while it runs — seen once is seen")
        store.apply(report(["a", "b", "net:/usr/local/bin/y"]))
        XCTAssertEqual(store.recentKeys, ["net:/usr/local/bin/y"], "a listener never seen before is new")
    }

    func testMarkingSeenAfterAnIncompleteFirstScanStartsNoPartialLedger() {
        let store = store()
        store.apply(report(["a"], incomplete: ["btm"]))
        store.markAllSeen()
        XCTAssertNil(ledger.load())
        store.apply(report(["a", "b", "c"]))
        XCTAssertTrue(store.recentKeys.isEmpty)
    }

    func testMarkingSeenLeavesHiddenAppleEntriesNew() {
        let store = store()
        store.apply(report(["a"]))
        var next = report(["a", "b"])
        next.items.append(item("com.apple.new", path: "/System/Library/LaunchAgents/com.apple.new.plist"))
        store.apply(next)
        store.markAllSeen()
        XCTAssertEqual(store.recentCount, 0)
        store.hideApple = false
        XCTAssertEqual(store.recentCount, 1, "never shown, so not seen")
        store.markAllSeen()
        store.apply(next)
        XCTAssertTrue(store.recentKeys.isEmpty)
    }

    func testAppleEntriesCountOnlyWhenShown() {
        let store = store()
        store.apply(report(["a"]))
        var next = report(["a"])
        next.items.append(item("com.apple.new", path: "/System/Library/LaunchAgents/com.apple.new.plist"))
        store.apply(next)
        XCTAssertEqual(store.recentKeys, ["com.apple.new"])
        XCTAssertEqual(store.recentCount, 0, "hidden like everywhere else")
        store.hideApple = false
        XCTAssertEqual(store.recentCount, 1)
    }

    func testWithoutLedgerNothingIsNewAndNothingIsWritten() {
        let store = InventoryStore(scanner: { _ in ScanReport(items: [], uncorrelated: [], warnings: []) })
        store.apply(report(["a"]))
        store.apply(report(["a", "b"]))
        store.markAllSeen()
        XCTAssertTrue(store.recentKeys.isEmpty)
        XCTAssertNil(ledger.load())
    }

    func testLedgerFileIsPrivateAndAnUnreadableOneStartsOver() throws {
        let store = store()
        store.apply(report(["a"]))
        let attributes = try FileManager.default.attributesOfItem(atPath: ledger.url.path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        let directory = try FileManager.default.attributesOfItem(atPath: ledger.url.deletingLastPathComponent().path)
        XCTAssertEqual((directory[.posixPermissions] as? NSNumber)?.intValue, 0o700)

        try Data("not json".utf8).write(to: ledger.url)
        let again = self.store()
        again.apply(report(["a", "b"]))
        XCTAssertTrue(again.recentKeys.isEmpty)
        XCTAssertEqual(ledger.load()?.keys, ["a", "b"])
    }

    // MARK: Tiles

    func testNothingToDoHasNoTodoTilesButAlwaysTheState() {
        var input = OverviewInput()
        input.scanned = true
        input.entries = 40
        input.lastScan = Date()
        input.helper = .ready(version: "0.3.0")
        input.access = .granted
        input.watching = true
        input.leftovers = 0
        let summary = OverviewSummary.build(from: input)
        XCTAssertTrue(summary.todo.isEmpty)
        XCTAssertEqual(summary.state.map(\.kind), [.inventory, .quarantine, .watch, .helperState, .access])
        XCTAssertEqual(summary.state.first?.value, "40")
        XCTAssertEqual(summary.state.first { $0.kind == .helperState }?.weight, .good)
    }

    func testEveryFindingBecomesATileThatLeadsToItsList() {
        var input = OverviewInput()
        input.scanned = true
        input.incompleteLayers = ["btm"]
        input.recent = 2
        input.seenSince = Date(timeIntervalSince1970: 1_780_000_000)
        input.orphans = 3
        input.queueProblems = 1
        input.queuePending = 4
        input.quarantineEntries = 9
        input.quarantineDue = 5
        input.quarantineDueSize = EntrySize(bytes: 2_000_000, files: 7, complete: true)
        input.suggestAfterDays = 90
        input.leftovers = 6
        input.helper = .outdated(running: "0.2.0")
        let summary = OverviewSummary.build(from: input)
        XCTAssertEqual(summary.todo.map(\.kind),
                       [.incomplete, .recent, .orphans, .queueProblems, .queuePending, .quarantineDue, .leftovers, .helper])
        func tile(_ kind: OverviewTile.Kind) -> OverviewTile? { summary.todo.first { $0.kind == kind } }
        XCTAssertEqual(tile(.recent)?.destination, .view(.recent))
        XCTAssertEqual(tile(.recent)?.value, "2")
        XCTAssertEqual(tile(.orphans)?.destination, .view(.orphans))
        XCTAssertEqual(tile(.queueProblems)?.destination, .view(.queue))
        XCTAssertEqual(tile(.queueProblems)?.weight, .problem)
        XCTAssertEqual(tile(.quarantineDue)?.destination, .view(.quarantine))
        XCTAssertTrue(tile(.quarantineDue)?.detail.contains("90") == true)
        XCTAssertEqual(tile(.leftovers)?.destination, .view(.leftovers))
        XCTAssertEqual(tile(.helper)?.destination, .settings)
        XCTAssertTrue(tile(.helper)?.detail.contains("0.2.0") == true)
        XCTAssertEqual(tile(.incomplete)?.destination, OverviewTile.Destination.none)
    }

    func testAHelperThatWasNeverSetUpIsAChoiceNotATask() {
        var input = OverviewInput()
        input.helper = .notSetUp
        input.access = .denied
        let summary = OverviewSummary.build(from: input)
        XCTAssertTrue(summary.todo.isEmpty)
        XCTAssertEqual(summary.state.first { $0.kind == .helperState }?.weight, .neutral)
        XCTAssertEqual(summary.state.first { $0.kind == .access }?.weight, .neutral)
        XCTAssertEqual(summary.state.first { $0.kind == .inventory }?.value, "…")
    }

    func testLeftoversNotCheckedYetAndWatchEvents() {
        var input = OverviewInput()
        input.leftovers = nil
        input.watching = true
        input.watchEvents = 2
        let summary = OverviewSummary.build(from: input)
        XCTAssertFalse(summary.todo.contains { $0.kind == .leftovers })
        let unchecked = summary.state.first { $0.kind == .leftoversUnchecked }
        XCTAssertEqual(unchecked?.destination, .view(.leftovers), "the check starts when the user opens the view, not by itself")
        XCTAssertEqual(summary.state.first { $0.kind == .watch }?.weight, .attention)
    }

    func testOverviewIsNoInventorySlice() {
        XCTAssertFalse(SidebarSelection.overview.isInventory)
        XCTAssertTrue(SidebarSelection.recent.isInventory)
    }
}
