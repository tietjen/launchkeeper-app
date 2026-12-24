//
//  ExtensionRemovalModelTests.swift
//  AppCoreTests — removing a system extension together with its app: what
//  is refused before the Finder is asked, how the Finder's answer and the
//  extension list turn into a result, and the next steps the entry offers.
//  Nothing here asks the Finder or reads the real Mac.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

@MainActor
final class ExtensionRemovalModelTests: XCTestCase {
    typealias Carrier = UpdatesModelTests.Carrier
    typealias Model = ExtensionRemovalModel
    nonisolated static let app = "/Applications/Driver.app"
    nonisolated static let id = "cn.vendor.Driver"

    /// A Mac from memory: the app is there until the Finder "moves" it.
    nonisolated static func sources(answer: Model.TrashResult = .moved, moves: Bool = true,
                                    states: [Model.ExtensionState] = [.gone], carries: Bool = true,
                                    calls: Carrier<[String]> = Carrier([])) -> Model.Sources {
        let present = Carrier(true)
        let looks = Carrier(0)
        return Model.Sources(
            carries: { _, _ in carries },
            exists: { _ in present.value },
            trash: { path in
                calls.value.append("trash " + path)
                if moves { present.value = false }
                return answer
            },
            state: { _ in
                defer { looks.value += 1 }
                return states[min(looks.value, states.count - 1)]
            },
            pause: { calls.value.append("pause") },
            ownPath: "/Applications/LaunchKeeper.app")
    }

    func testRemovedWhenTheListDropsTheExtension() {
        let calls = Carrier<[String]>([])
        let outcome = Model.perform(app: Self.app, identifier: Self.id,
                                    sources: Self.sources(states: [.present, .present, .gone], calls: calls))
        XCTAssertEqual(outcome, .removed)
        XCTAssertEqual(calls.value, ["trash " + Self.app, "pause", "pause"], "looks again until macOS dropped it")
    }

    func testMarkedForRemovalCountsAsAfterRestart() {
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(states: [.leavingAtRestart])), .afterRestart)
        // A state in between is looked at again — usually the extension is gone a moment later.
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(states: [.leaving, .gone])), .removed)
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id, sources: Self.sources(states: [.leaving]),
                                     looks: 2), .afterRestart)
    }

    func testNoAnswerLeavesTheResultOpen() {
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(answer: .noAnswer, moves: false)), .open)
        XCTAssertEqual(Model.trashResult(exitCode: 1, stderr: "execution error: AppleEvent timed out. (-1712)"), .noAnswer)
        XCTAssertEqual(Model.trashResult(exitCode: -2, stderr: "timeout after 3660.0s"), .noAnswer)
    }

    func testAnExtensionThatStaysIsSaidSo() {
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id, sources: Self.sources(states: [.present]),
                                     looks: 3), .extensionStays)
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id, sources: Self.sources(states: [.unknown]),
                                     looks: 2), .unchecked, "an unreadable list is not a success")
    }

    func testWhereTheAppIsDecidesNotWhatTheFinderSaid() {
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(answer: .cancelled, moves: false)), .cancelled)
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(answer: .notAllowed, moves: false)), .notAllowed)
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(answer: .failed("x"), moves: false)), .failed("x"))
        // The Finder complained, but the app is gone: read the list anyway.
        XCTAssertEqual(Model.perform(app: Self.app, identifier: Self.id,
                                     sources: Self.sources(answer: .failed("x"), moves: true)), .removed)
        if case .failed = Model.perform(app: Self.app, identifier: Self.id,
                                        sources: Self.sources(answer: .moved, moves: false)) {} else {
            XCTFail("a success with the app still in place is a failure")
        }
    }

    func testRefusesBeforeAskingTheFinder() {
        let calls = Carrier<[String]>([])
        let sources = Self.sources(calls: calls)
        for (app, id) in [("/Applications/LaunchKeeper.app", Self.id), ("Driver.app", Self.id),
                          ("/Applications/../Applications/Driver.app", Self.id), ("/Applications/Driver", Self.id),
                          ("/Applications/Suite.app/Contents/Resources/Driver.app", Self.id),
                          ("/Users/x/.Trash/Driver.app", Self.id), ("/Volumes/Backup/Driver.app", Self.id),
                          ("/applications/launchkeeper.APP", Self.id),
                          (Self.app, "../../x"), (Self.app, "a/b"), (Self.app, "")] {
            if case .refused = Model.perform(app: app, identifier: id, sources: sources) {} else {
                XCTFail("\(app) / \(id) must be refused")
            }
        }
        if case .refused = Model.perform(app: Self.app, identifier: Self.id,
                                         sources: Self.sources(carries: false, calls: calls)) {} else {
            XCTFail("an app that does not carry the extension is never moved")
        }
        XCTAssertEqual(calls.value, [], "the Finder was never asked")
    }

    func testReadsTheFindersAnswer() {
        XCTAssertEqual(Model.trashResult(exitCode: 0, stderr: ""), .moved)
        XCTAssertEqual(Model.trashResult(exitCode: 1, stderr: "execution error: Not authorized to send Apple events to Finder. (-1743)\n"), .notAllowed)
        XCTAssertEqual(Model.trashResult(exitCode: 1, stderr: "execution error: User canceled. (-128)"), .cancelled)
        XCTAssertEqual(Model.trashResult(exitCode: 1, stderr: " boom \n"), .failed("boom"))
    }

    func testReadsTheExtensionList() {
        func record(_ id: String, _ state: String) -> SystemExtensionRecord {
            SystemExtensionRecord(kind: "driver_extension", enabled: true, active: true, bundleIdentifier: id,
                                  name: id, state: state)
        }
        XCTAssertEqual(Model.state(of: Self.id, in: [record("other", "activated enabled")]), .gone)
        XCTAssertEqual(Model.state(of: Self.id, in: [record(Self.id, "activated enabled")]), .present)
        XCTAssertEqual(Model.state(of: Self.id, in: [record(Self.id, "terminated waiting to uninstall on reboot")]),
                       .leavingAtRestart)
        XCTAssertEqual(Model.state(of: Self.id, in: [record(Self.id, "terminating for uninstall")]), .leaving)
        XCTAssertEqual(Model.state(of: Self.id, in: [record(Self.id, "terminated waiting to uninstall on reboot"),
                                                     record(Self.id, "activated enabled")]), .present)
    }

    func testTheModelKeepsTheReportAndRunsOneAtATime() async {
        let calls = Carrier<[String]>([])
        let gate = DispatchSemaphore(value: 0)
        var sources = Self.sources(calls: calls)
        let trash = sources.trash
        sources.trash = { gate.wait(); return trash($0) }
        let model = Model(sources: sources)
        let first = Task { await model.remove(app: Self.app, identifier: Self.id) }
        while model.running == nil { await Task.yield() }
        // A second request while the Finder is asking is dropped.
        await model.remove(app: "/Applications/Other.app", identifier: "x.other")
        gate.signal()
        await first.value
        XCTAssertNil(model.running)
        XCTAssertEqual(model.report, Model.Report(identifier: Self.id, app: Self.app, outcome: .removed))
        XCTAssertEqual(calls.value, ["trash " + Self.app])
    }

    func testAnExtensionWithItsAppOffersTheRemoval() {
        var item = BackgroundItem(key: "sysext:" + Self.id, displayName: Self.id, type: .systemExtension, path: nil,
                                  label: nil, domain: .system, category: .systemExtensions)
        item.bundleIdentifier = Self.id
        item.metadata["sysext-host-app"] = Self.app
        let kinds = EntrySummary.nextSteps(for: item).map(\.kind)
        XCTAssertTrue(kinds.contains(.removeWithApp(app: Self.app, identifier: Self.id)))
        XCTAssertTrue(kinds.contains(.openApp(Self.app)))
        XCTAssertTrue(kinds.contains(.reveal(Self.app)))

        item.metadata["sysext-host-app"] = "not found"
        XCTAssertFalse(EntrySummary.nextSteps(for: item).contains { if case .removeWithApp = $0.kind { true } else { false } },
                       "without its app there is nothing the Finder could move")
    }
}
