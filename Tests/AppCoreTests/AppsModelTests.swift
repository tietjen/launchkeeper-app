//
//  AppsModelTests.swift
//  AppCoreTests — the "Apps" view's model: loading off the main thread,
//  rows for every installed app, filters, ledgers per app and after a reload.
//  Nothing here reads the real Mac: every source is a closure.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

@MainActor
final class AppsModelTests: XCTestCase {
    nonisolated static let alpha = AppIdentity(bundleIdentifier: "com.vendor.alpha", name: "Alpha",
                                               path: "/Applications/Alpha.app", teamIdentifier: "TEAM123456")
    nonisolated static let beta = AppIdentity(bundleIdentifier: "org.other.beta", name: "beta",
                                              path: "/Applications/beta.app")
    nonisolated static let twin = AppIdentity(bundleIdentifier: "com.vendor.alpha", name: "Alpha",
                                              path: "/Users/alice/Applications/Alpha.app")

    nonisolated static func item(_ key: String) -> BackgroundItem {
        BackgroundItem(key: key, displayName: key, type: .launchAgentUser,
                       path: "/Users/alice/Library/LaunchAgents/\(key).plist", label: key, domain: .user)
    }

    /// Sources that tie every item whose key starts with an app's id to that app.
    nonisolated static func sources(apps: [AppIdentity] = [beta, alpha],
                                    ledgerCalls: Counter = Counter()) -> AppsModel.Sources {
        AppsModel.Sources(
            apps: {
                XCTAssertFalse(Thread.isMainThread)
                return apps
            },
            group: { items, apps in
                XCTAssertFalse(Thread.isMainThread)
                var groups: [AppGroup] = []
                var rest: [AppGroupMember] = []
                for item in items {
                    if let app = apps.first(where: { item.key.hasPrefix($0.bundleIdentifier) }) {
                        if let index = groups.firstIndex(where: { $0.id == app.path }) {
                            groups[index].members.append(AppGroupMember(key: item.key, rule: .identifierPrefix))
                        } else {
                            groups.append(AppGroup(id: app.path, kind: .installed, app: app, name: app.name,
                                                   bundlePath: app.path, present: true,
                                                   members: [AppGroupMember(key: item.key, rule: .identifierPrefix)]))
                        }
                    } else {
                        rest.append(AppGroupMember(key: item.key))
                    }
                }
                if !rest.isEmpty { groups.append(AppGroup(id: AppGrouping.noneID, kind: .none, name: "", members: rest)) }
                return groups
            },
            ledger: { app, all in
                XCTAssertFalse(Thread.isMainThread)
                ledgerCalls.increment()
                return [LedgerEntry(path: app.path, kind: "application", rule: .application, detail: "\(all.count) apps")]
            })
    }

    /// Counts calls from the detached tasks.
    final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func increment() { lock.lock(); count += 1; lock.unlock() }
        var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    }

    func testEveryInstalledAppIsARowSortedByNameWithItsEntries() async {
        let model = AppsModel(sources: Self.sources())
        // An inventory that arrives before the apps are read is kept, not lost.
        await model.regroup([Self.item("com.vendor.alpha.helper"), Self.item("homebrew.mxcl.thing")])
        XCTAssertTrue(model.groups.isEmpty)
        await model.reload()
        XCTAssertTrue(model.loaded)
        XCTAssertEqual(model.installed.map(\.name), ["Alpha", "beta"])
        XCTAssertEqual(model.installed.map(\.members.count), [1, 0])
        XCTAssertEqual(model.others.map(\.kind), [.none])
        XCTAssertEqual(model.others.first?.members.map(\.key), ["homebrew.mxcl.thing"])
    }

    func testFiltersHideRowsButNotTheSelectedGroup() async {
        let model = AppsModel(sources: Self.sources())
        await model.reload()
        await model.regroup([Self.item("com.vendor.alpha.helper"), Self.item("homebrew.mxcl.thing")])
        model.onlyWithEntries = true
        XCTAssertEqual(model.installed.map(\.name), ["Alpha"])
        model.onlyWithEntries = false
        model.search = "  TEAM123  "
        XCTAssertEqual(model.installed.map(\.name), ["Alpha"])
        XCTAssertTrue(model.others.isEmpty)
        model.search = "org.other"
        XCTAssertEqual(model.installed.map(\.name), ["beta"])
        // The detail of a selected row stays reachable while the search hides it.
        XCTAssertEqual(model.group(for: Self.alpha.path)?.members.count, 1)
        XCTAssertEqual(model.group(for: Self.beta.path)?.kind, .installed)
        XCTAssertNil(model.group(for: "/Applications/Gone.app"))
        XCTAssertNil(model.group(for: nil))
    }

    func testANewInventoryReplacesTheGrouping() async {
        let model = AppsModel(sources: Self.sources())
        await model.reload()
        await model.regroup([Self.item("com.vendor.alpha.helper")])
        XCTAssertEqual(model.installed.first?.members.count, 1)
        await model.regroup([])
        XCTAssertEqual(model.installed.map(\.members.count), [0, 0])
        XCTAssertTrue(model.others.isEmpty)
    }

    func testLedgerIsWorkedOutOncePerAppAndAgainAfterAReload() async {
        let calls = Counter()
        let model = AppsModel(sources: Self.sources(ledgerCalls: calls))
        await model.reload()
        let before = model.generation
        await model.loadLedger(for: Self.alpha.path)
        await model.loadLedger(for: Self.alpha.path)
        XCTAssertEqual(calls.value, 1)
        XCTAssertEqual(model.ledgers[Self.alpha.path]?.first?.detail, "2 apps")
        // No installed app, no ledger.
        await model.loadLedger(for: AppGrouping.noneID)
        XCTAssertEqual(calls.value, 1)
        await model.reload()
        XCTAssertGreaterThan(model.generation, before)
        XCTAssertNil(model.ledgers[Self.alpha.path])
        await model.loadLedger(for: Self.alpha.path)
        XCTAssertEqual(calls.value, 2)
        XCTAssertTrue(model.ledgerLoading.isEmpty)
    }

    func testAppsWithTheSameNameAreKnownAsAmbiguous() async {
        let model = AppsModel(sources: Self.sources(apps: [Self.alpha, Self.twin, Self.beta]))
        await model.reload()
        XCTAssertEqual(model.ambiguousNames, ["alpha"])
        XCTAssertEqual(model.installed.count, 3)
    }

    func testLedgerSectionsFollowTheConfidenceAndLeaveEmptyLevelsOut() {
        let certain = LedgerEntry(path: "/a", kind: "preferences", rule: .exactIdentifier, detail: "")
        let capped = LedgerEntry(path: "/b", kind: "caches", rule: .exactIdentifier, detail: "", caveat: "twin")
        let unclear = LedgerEntry(path: "/c", kind: "logs", rule: .nameOnly, detail: "")
        let sections = LedgerSection.build([unclear, capped, certain])
        XCTAssertEqual(sections.map(\.confidence), [.certain, .likely, .unclear])
        XCTAssertEqual(sections.map { $0.entries.map(\.path) }, [["/a"], ["/b"], ["/c"]])
        XCTAssertEqual(LedgerSection.build([certain]).map(\.confidence), [.certain])
        XCTAssertTrue(LedgerSection.build([]).isEmpty)
    }

    func testTheAppsViewIsNotAnInventorySlice() {
        XCTAssertFalse(SidebarSelection.apps.isInventory)
    }
}

/// What the detail view relies on (review 2026-12-16, B1 and S3).
@MainActor
final class AppsModelStalenessTests: XCTestCase {
    /// Lets a source wait until the test opens it.
    final class Gate: @unchecked Sendable {
        private let semaphore = DispatchSemaphore(value: 0)
        func wait() { semaphore.wait() }
        func open() { semaphore.signal() }
    }

    func testGenerationChangesTogetherWithForgettingTheLedgers() async {
        let model = AppsModel(sources: AppsModelTests.sources())
        await model.reload()
        let path = AppsModelTests.alpha.path
        await model.loadLedger(for: path)
        XCTAssertNotNil(model.ledgers[path])
        let before = model.generation
        let reload = Task { await model.reload() }
        // Until the reload's result is in, nothing the view watches has moved:
        // it must not ask for a ledger that is about to be forgotten.
        await Task.yield()
        if model.generation == before { XCTAssertNotNil(model.ledgers[path]) }
        await reload.value
        XCTAssertEqual(model.generation, before + 1)
        XCTAssertNil(model.ledgers[path])
        // The view's task fires on the new generation and gets a fresh ledger.
        await model.loadLedger(for: path)
        XCTAssertNotNil(model.ledgers[path])
    }

    func testALedgerFromBeforeAReloadIsDroppedAndCanBeAskedForAgain() async {
        let gate = Gate()
        let calls = AppsModelTests.Counter()
        var sources = AppsModelTests.sources()
        sources.ledger = { app, _ in
            calls.increment()
            if calls.value == 1 { gate.wait() }
            return [LedgerEntry(path: app.path, kind: "application", rule: .application, detail: "call \(calls.value)")]
        }
        let model = AppsModel(sources: sources)
        await model.reload()
        let path = AppsModelTests.alpha.path
        let slow = Task { await model.loadLedger(for: path) }
        while calls.value == 0 { await Task.yield() }
        await model.reload()
        // The old request is still running — the new one must not be turned away.
        XCTAssertTrue(model.ledgerLoading.isEmpty)
        await model.loadLedger(for: path)
        XCTAssertEqual(model.ledgers[path]?.first?.detail, "call 2")
        gate.open()
        await slow.value
        XCTAssertEqual(model.ledgers[path]?.first?.detail, "call 2")
        XCTAssertTrue(model.ledgerLoading.isEmpty)
    }

    func testOnlyTheNewestGroupingIsKept() async {
        let gate = Gate()
        let calls = AppsModelTests.Counter()
        var sources = AppsModelTests.sources()
        let group = sources.group
        sources.group = { items, apps in
            calls.increment()
            // The first grouping after the initial one finishes last.
            if calls.value == 2 { gate.wait() }
            return group(items, apps)
        }
        let model = AppsModel(sources: sources)
        await model.reload()
        let old = Task { await model.regroup([AppsModelTests.item("com.vendor.alpha.old")]) }
        while calls.value < 2 { await Task.yield() }
        await model.regroup([AppsModelTests.item("org.other.beta.new")])
        gate.open()
        await old.value
        XCTAssertEqual(model.installed.map(\.members.count), [0, 1])
    }
}
