//
//  QueueModelTests.swift
//  AppCoreTests — the work queue: one target once, plans for all at once,
//  administrator items to the helper (one call), failures do not stop the
//  rest, the queue survives a restart, the way back is offered.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

/// Answers batches from a table and records every call.
final class StubBatch: BatchPerforming, @unchecked Sendable {
    /// Plan per request (dry-run); `admin` marks a plan with a sudo step.
    var plans: [ActionRequest: (admin: Bool, refused: String?)] = [:]
    /// Result per request when executed; missing = done.
    var failures: [ActionRequest: String] = [:]
    /// Undo hint per request.
    var undo: [ActionRequest: String] = [:]
    /// Preflight finding per request (dry-run) — a blocking one makes the plan unrunnable.
    var findings: [ActionRequest: PreflightFinding] = [:]
    /// Answer every executed request as "not authorized" (cancelled Touch ID).
    var denyAuthorization = false
    private(set) var calls: [(requests: [ActionRequest], apply: Bool)] = []

    func performBatch(_ requests: [ActionRequest], apply: Bool, shouldContinue: @escaping @Sendable () -> Bool,
                      progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome] {
        calls.append((requests, apply))
        return requests.enumerated().map { index, request in
            let outcome: ActionOutcome
            if !apply {
                let plan = plans[request] ?? (false, nil)
                let step = ActionOutcome.Step(id: 0, command: plan.admin ? "/usr/bin/sudo x" : "/bin/launchctl x",
                                              description: "x", needsAdmin: plan.admin)
                var planned = ActionOutcome(state: plan.refused.map { .refused($0) } ?? .planned, steps: [step],
                                            messages: [], undo: nil)
                if let finding = findings[request] { planned.preflight = PreflightReport(findings: [finding]) }
                outcome = planned
            } else if !shouldContinue() {
                outcome = ActionOutcome(state: .refused("stopped"), steps: [], messages: [], undo: nil)
            } else if denyAuthorization {
                var denied = ActionOutcome(state: .refused("Anmeldung abgebrochen"), steps: [], messages: [], undo: nil)
                denied.authorizationDenied = true
                outcome = denied
            } else if let failure = failures[request] {
                outcome = ActionOutcome(state: .failed(failure), steps: [], messages: [], undo: nil)
            } else {
                outcome = ActionOutcome(state: .done, steps: [], messages: [], undo: undo[request])
            }
            progress(index, outcome)
            return outcome
        }
    }
}

@MainActor
final class QueueModelTests: XCTestCase {
    private func entry(_ key: String, _ operation: String = "disable") -> QueueItem {
        QueueItem(target: .entry(key: key), title: key, origin: "Inventar", action: .remediation(operation: operation, key: key))
    }

    func testOneTargetIsQueuedOnceAndTakesTheNewAction() {
        let queue = QueueModel(local: StubBatch(), storeURL: nil)
        XCTAssertEqual(queue.add([entry("a"), entry("b")]), 2)
        XCTAssertEqual(queue.add([entry("a", "remove")]), 0, "already queued")
        XCTAssertEqual(queue.items.count, 2)
        XCTAssertEqual(queue.items[0].action, .remediation(operation: "remove", key: "a"))
    }

    func testAPlanPreflightBlocksIsRefusedAndNeverStarted() async {
        // Kit 0.14: leftovers with a container, no Full Disk Access — the
        // queue of 2026-11-01 ran 26 of these into failures.
        let local = StubBatch()
        let blocked = ActionRequest.leftovers(bundleID: "com.vendor.app")
        let warned = ActionRequest.remediation(operation: "remove", key: "w")
        local.findings[blocked] = .needsFullDiskAccess(path: "/Users/a/Library/Containers/com.vendor.app")
        local.findings[warned] = .serviceStillLoaded(target: "gui/501/w")
        let queue = QueueModel(local: local, storeURL: nil)
        _ = queue.add([QueueItem(target: .leftovers(bundleID: "com.vendor.app"), title: "app", origin: "Reste", action: blocked),
                       entry("w", "remove")])
        await queue.plan()
        guard case .refused(let reason) = queue.items[0].status else { return XCTFail("\(queue.items[0].status)") }
        XCTAssertTrue(reason.hasPrefix("preflight: needs Full Disk Access"), reason)
        XCTAssertEqual(QueueFailureHint.explain(queue.items[0])?.settingsURL, QueueFailureHint.fullDiskAccessURL)
        XCTAssertEqual(queue.items[1].status, .planned(needsAdmin: false), "a warning does not block")

        await queue.execute()
        XCTAssertEqual(local.calls.filter(\.apply).map(\.requests), [[warned]], "the blocked item was never executed")
        XCTAssertTrue(queue.items[0].status.isRefusal)
        XCTAssertEqual(queue.items[1].status, .done)

        // Access granted: "Erneut versuchen" and a new check make it ready.
        local.findings[blocked] = nil
        queue.retryProblems()
        XCTAssertEqual(queue.items[0].status, .pending)
        await queue.plan()
        XCTAssertEqual(queue.items[0].status, .planned(needsAdmin: false))
    }

    // MARK: Irreversible items need a confirmation that names them

    func testAPurgeRunsOnlyWhenItWasConfirmedForThisRun() async {
        let local = StubBatch()
        let purge = QueueItem(target: .quarantine(name: "q1"), title: "q1", origin: "Quarantäne",
                              action: .purge(quarantine: "q1", system: false))
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([purge, entry("a")])
        XCTAssertEqual(queue.irreversibleOpen.map(\.id), [purge.id])

        await queue.execute()   // nothing confirmed
        XCTAssertEqual(local.calls.last?.requests, [.remediation(operation: "disable", key: "a")], "the purge was not sent")
        guard case .refused = queue.items[0].status else { return XCTFail("unconfirmed purge must be refused") }
        XCTAssertEqual(queue.items[1].status, .done)

        // Review 2026-12-16, B1: the refused purge is planned again by the
        // next run — it must still not run unasked, and still be asked about.
        XCTAssertEqual(queue.irreversibleOpen.map(\.id), [purge.id], "a refused purge is asked about again")
        queue.add([entry("b")])
        await queue.execute()
        XCTAssertFalse(local.calls.contains { $0.apply && $0.requests.contains(purge.action) })
        guard case .refused = queue.items[0].status else { return XCTFail("still refused") }

        queue.add([entry("c")])
        await queue.execute(confirmedIrreversible: [purge.id])
        XCTAssertTrue(local.calls.contains { $0.apply && $0.requests.contains(purge.action) })
        XCTAssertEqual(queue.items[0].status, .done)
        XCTAssertTrue(queue.irreversibleOpen.isEmpty)
    }

    func testAConfirmationCoversOnlyTheItemsItNamed() async {
        let local = StubBatch()
        let one = QueueItem(target: .quarantine(name: "q1"), title: "q1", origin: "Quarantäne",
                            action: .purge(quarantine: "q1", system: false))
        let two = QueueItem(target: .quarantine(name: "q2"), title: "q2", origin: "Quarantäne",
                            action: .purge(quarantine: "q2", system: false))
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([one, two])
        await queue.execute(confirmedIrreversible: [one.id])
        XCTAssertEqual(queue.items[0].status, .done)
        guard case .refused = queue.items[1].status else { return XCTFail("q2 was not in the confirmation") }
        XCTAssertFalse(local.calls.contains { $0.apply && $0.requests.contains(two.action) })
    }

    func testPlanThenRunSplitsAdminItemsToTheHelperInOneCall() async {
        let local = StubBatch(), helper = StubBatch()
        let a = ActionRequest.remediation(operation: "disable", key: "a")
        let b = ActionRequest.remediation(operation: "disable", key: "b")
        let c = ActionRequest.remediation(operation: "disable", key: "c")
        local.plans = [b: (true, nil), c: (true, nil)]
        local.failures = [a: "exit 1"]
        let queue = QueueModel(local: local, storeURL: nil)
        queue.privileged = helper
        queue.add([entry("a"), entry("b"), entry("c")])

        await queue.execute()   // plans first (pending items)
        XCTAssertEqual(local.calls.map(\.apply), [false, true], "one plan for all, then the app's own items")
        XCTAssertEqual(local.calls[0].requests.count, 3, "every item planned in ONE batch")
        XCTAssertEqual(helper.calls.count, 1, "one helper call — one Touch ID")
        XCTAssertEqual(helper.calls[0].requests, [b, c])
        XCTAssertEqual(queue.items.map(\.status), [.failed("exit 1"), .done, .done], "a failure does not stop the rest")
        XCTAssertEqual(queue.phase, .idle)
    }

    func testCancelledTouchIDRunsNothingElse() async {
        // Review S2: cancelling the dialog means "do nothing" — also for the app's own items.
        let local = StubBatch(), helper = StubBatch()
        local.plans = [.remediation(operation: "disable", key: "admin"): (true, nil)]
        helper.denyAuthorization = true
        let queue = QueueModel(local: local, storeURL: nil)
        queue.privileged = helper
        queue.add([entry("admin"), entry("local")])
        await queue.execute()
        XCTAssertEqual(local.calls.map(\.apply), [false], "the app's own item did not run")
        guard case .refused = queue.items[1].status else { return XCTFail("\(queue.items[1].status)") }
    }

    func testNoWayBackForStatusesReadFromTheFile() throws {
        // Review C3: a "done" from queue.json proves nothing — only this session's runs get a way back.
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        var forged = entry("x")
        forged.status = .done
        try JSONEncoder().encode([forged]).write(to: url)
        let queue = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertEqual(queue.items.first?.status, .done)
        XCTAssertTrue(queue.undoItems().isEmpty)
        let permissions = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        queue.clearDone()
        let after = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        XCTAssertEqual(after, 0o600, "saved owner-only (was \(String(describing: permissions)))")
    }

    func testAdminItemsWithoutHelperAreRefusedWithTheReason() async {
        let local = StubBatch()
        local.plans = [.remediation(operation: "disable", key: "a"): (true, nil)]
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([entry("a")])
        await queue.execute()
        guard case .refused(let reason) = queue.items[0].status else { return XCTFail("\(queue.items[0].status)") }
        XCTAssertTrue(reason.contains("Hilfsprogramm"), reason)
        XCTAssertEqual(local.calls.map(\.apply), [false], "nothing executed")
    }

    func testGateRefusalsAreShownAndNotRun() async {
        let local = StubBatch()
        local.plans = [.remediation(operation: "disable", key: "apple"): (false, "Apple system component")]
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([entry("apple"), entry("b")])
        await queue.execute()
        XCTAssertEqual(queue.items.map(\.status), [.refused("Apple system component"), .done])
        XCTAssertEqual(local.calls.last?.requests, [.remediation(operation: "disable", key: "b")])
    }

    func testQueueSurvivesARestart() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let first = QueueModel(local: StubBatch(), storeURL: url)
        first.add([entry("a"), QueueItem(target: .quarantine(name: "q1"), title: "q1", origin: "Quarantäne",
                                         action: .restore(quarantine: "q1"))])
        let second = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertEqual(second.items.map(\.target), [.entry(key: "a"), .quarantine(name: "q1")])
        second.clear()
        XCTAssertTrue(QueueModel(local: StubBatch(), storeURL: url).items.isEmpty, "clearing is saved too")
    }

    func testWayBackInvertsAndRestores() async {
        let local = StubBatch()
        let removal = ActionRequest.remediation(operation: Controllability.removeWorking, key: "w")
        local.undo = [removal: "launchkeeper quarantine restore 2026-09-27-1Z-remove-w.plist && launchkeeper enable w"]
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([entry("a"), QueueItem(target: .entry(key: "w"), title: "w", origin: "Inventar", action: removal)])
        await queue.execute()
        let back = queue.undoItems().map(\.action)
        XCTAssertEqual(back, [.remediation(operation: "enable", key: "a"), .restore(quarantine: "2026-09-27-1Z-remove-w.plist")])
        XCTAssertNil(QueueModel.quarantineName(inUndo: "launchkeeper quarantine restore <the new quarantine entry>"))
    }

    func testUninstallingAPackageFlagsItsQueuedEntries() {
        let queue = QueueModel(local: StubBatch(), storeURL: nil)
        queue.add([entry("from.pkg"), entry("other"),
                   QueueItem(target: .package(id: "com.vendor.pkg"), title: "pkg", origin: "Pakete",
                             action: .uninstall(package: "com.vendor.pkg"))])
        let hints = queue.conflicts { $0 == "from.pkg" ? "com.vendor.pkg" : nil }
        XCTAssertEqual(hints.count, 1)
        XCTAssertNotNil(hints[queue.items[0].id])
    }

    // MARK: By hand (step 4)

    func testByHandItemsAreNeverPlannedOrRunAndTickOffAfterAScan() async {
        let local = StubBatch()
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([QueueItem(target: .entry(key: "login"), title: "App", origin: "Hintergrund", action: .manual(key: "login"),
                             manualBaseline: true),
                   QueueItem(target: .entry(key: "gone"), title: "Old", origin: "Hintergrund", action: .manual(key: "gone")),
                   entry("auto")])
        XCTAssertEqual(queue.items[0].status, .manual(done: false))
        await queue.execute()
        XCTAssertEqual(local.calls.flatMap(\.requests), [.remediation(operation: "disable", key: "auto"),
                                                         .remediation(operation: "disable", key: "auto")],
                       "only the automatic item is planned and run")
        XCTAssertEqual(queue.items[0].status, .manual(done: false))

        // After a scan: "login" still enabled, "gone" no longer in the inventory.
        XCTAssertEqual(queue.updateManual { $0 == "login" ? true : nil }, 1)
        XCTAssertEqual(queue.items.map(\.status), [.manual(done: false), .manual(done: true), .done])
        // Switched off in System Settings → ticked off by the next scan.
        XCTAssertEqual(queue.updateManual { $0 == "login" ? false : nil }, 1)
        queue.clearDone()
        XCTAssertTrue(queue.items.isEmpty, "finished by-hand items are cleared with the done ones")
    }

    func testByHandItemsSurviveARestartAndCanBeTickedByHand() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let first = QueueModel(local: StubBatch(), storeURL: url)
        first.add([QueueItem(target: .entry(key: "ext"), title: "Ext", origin: "Inventar", action: .manual(key: "ext"),
                             manualBaseline: false)])
        let second = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertEqual(second.items.first?.manualBaseline, false)
        XCTAssertEqual(second.updateManual { _ in false }, 0, "was off already: only its disappearance counts")
        second.setManual(done: true, for: second.items[0].id)
        XCTAssertEqual(QueueModel(local: StubBatch(), storeURL: url).items.first?.status, .manual(done: true))
    }

    func testIncompleteScansNeverTickOffMissingEntriesAndReopeningHolds() {
        // Review 2026-09-27 (B1): a timed-out BTM dump lacks all login items.
        let queue = QueueModel(local: StubBatch(), storeURL: nil)
        queue.add([QueueItem(target: .entry(key: "login"), title: "App", origin: "Hintergrund", action: .manual(key: "login"),
                             manualBaseline: true)])
        XCTAssertEqual(queue.updateManual(complete: false) { _ in nil }, 0, "missing in an incomplete scan proves nothing")
        XCTAssertEqual(queue.updateManual(complete: false) { _ in false }, 1, "switched off counts even then")

        // Review C3: opened again by the user, with the current state as baseline — the next scan leaves it open.
        let id = queue.items[0].id
        queue.setManual(done: false, for: id, enabledNow: false)
        XCTAssertEqual(queue.updateManual { _ in false }, 0)
        XCTAssertEqual(queue.items[0].status, .manual(done: false))
        // A gone entry cannot be opened again.
        queue.setManual(done: true, for: id)
        queue.setManual(done: false, for: id, enabledNow: nil)
        XCTAssertEqual(queue.items[0].status, .manual(done: true))
    }

    func testListenersAreNeverTickedOffByAScan() {
        // Review C7: a listener vanishes whenever its program quits — only the user can say done.
        let queue = QueueModel(local: StubBatch(), storeURL: nil)
        queue.add([QueueItem(target: .entry(key: "net:/usr/local/bin/srv"), title: "srv", origin: "Netzwerk",
                             action: .manual(key: "net:/usr/local/bin/srv"), manualBaseline: true)])
        XCTAssertTrue(queue.items[0].isListener)
        XCTAssertEqual(queue.updateManual { _ in nil }, 0, "gone from a complete scan")
        XCTAssertEqual(queue.updateManual { _ in false }, 0)
        let id = queue.items[0].id
        queue.setManual(done: true, for: id)
        XCTAssertEqual(queue.items[0].status, .manual(done: true))
        // Unlike other entries, a gone listener can be opened again.
        queue.setManual(done: false, for: id, enabledNow: nil)
        XCTAssertEqual(queue.items[0].status, .manual(done: false))
    }

    func testUnreadableItemsDropAloneAndTheFileIsKeptAside() throws {
        // Review C4: a newer version's status (after a downgrade) must not empty the queue.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID())")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("queue.json")
        func asideFiles() throws -> [URL] {
            try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasPrefix("queue-unreadable-") }
                .sorted().map { dir.appendingPathComponent($0) }
        }
        // good, unknown status, good, not an object at all — the broken ones in the middle.
        var array = try XCTUnwrap(JSONSerialization.jsonObject(
            with: JSONEncoder().encode([entry("a"), entry("b"), entry("c")])) as? [Any])
        var broken = try XCTUnwrap(array[1] as? [String: Any])
        broken["status"] = ["fromTheFuture": [:] as [String: Any]]
        array[1] = broken
        array.append(42)
        let original = try JSONSerialization.data(withJSONObject: array)
        try original.write(to: url)

        let queue = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertEqual(queue.items.map(\.title), ["a", "c"], "only the unreadable items are dropped")
        XCTAssertNotNil(queue.loadNotice)
        let aside = try asideFiles()
        XCTAssertEqual(aside.count, 1)
        XCTAssertEqual(try Data(contentsOf: aside[0]), original, "kept unchanged")
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: aside[0].path)[.posixPermissions] as? Int, 0o600)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int, 0o600)
        XCTAssertEqual(try FileManager.default.attributesOfItem(atPath: dir.path)[.posixPermissions] as? Int, 0o700)
        XCTAssertNil(QueueModel(local: StubBatch(), storeURL: url).loadNotice, "the readable part was saved: reported once")

        // Not JSON at all: nothing readable, still kept aside, byte for byte.
        try FileManager.default.removeItem(at: aside[0])
        let garbage = Data("garbage".utf8)
        try garbage.write(to: url)
        let unreadable = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertTrue(unreadable.items.isEmpty)
        XCTAssertNotNil(unreadable.loadNotice)
        XCTAssertEqual(try asideFiles().map { try Data(contentsOf: $0) }, [garbage])

        // Empty file: never written by `save` — treated as no file, no notice.
        try Data().write(to: url)
        XCTAssertNil(QueueModel(local: StubBatch(), storeURL: url).loadNotice)
    }

    func testUnreadableFileIsNeverOverwrittenWhenItCannotBeKeptAside() throws {
        // Review 2026-09-28 (S1): without a copy aside, queue.json is the only copy.
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("queue-\(UUID())")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("queue.json")
        let garbage = Data("garbage".utf8)
        try garbage.write(to: url)
        // An immutable directory: no new file (no copy aside, no rename) — and no chmod either.
        XCTAssertEqual(chflags(dir.path, UInt32(UF_IMMUTABLE)), 0)
        defer {
            chflags(dir.path, 0)
            try? FileManager.default.removeItem(at: dir)
        }
        let queue = QueueModel(local: StubBatch(), storeURL: url)
        XCTAssertNotNil(queue.loadNotice)
        chflags(dir.path, 0)   // saving would work again now — it must still not happen
        queue.add([entry("x")])
        XCTAssertEqual(try Data(contentsOf: url), garbage, "held for the session")
        XCTAssertTrue(try FileManager.default.contentsOfDirectory(atPath: dir.path) == ["queue.json"])
    }

    func testViewsFindWhatIsQueuedAndCanTakeItOut() {
        // TJ 2026-09-27: queued rows are marked in their view and can be taken out there.
        let queue = QueueModel(local: StubBatch(), storeURL: nil)
        queue.add([entry("a"), QueueItem(target: .package(id: "com.vendor.pkg"), title: "pkg", origin: "Pakete",
                                         action: .uninstall(package: "com.vendor.pkg"))])
        XCTAssertEqual(queue.item(for: .entry(key: "a"))?.action, .remediation(operation: "disable", key: "a"))
        XCTAssertNil(queue.item(for: .entry(key: "b")))
        queue.remove([queue.item(for: .package(id: "com.vendor.pkg"))!.id])
        XCTAssertNil(queue.item(for: .package(id: "com.vendor.pkg")))
    }

    func testGuidesPointToTheRightPlace() {
        func item(_ type: ItemType, _ category: ItemCategory) -> BackgroundItem {
            BackgroundItem(key: "k", displayName: "k", type: type, path: nil, label: nil, domain: .user, category: category)
        }
        XCTAssertEqual(ManualGuide.for(item(.loginItem, .loginItems)).url, ManualGuide.loginItems)
        XCTAssertEqual(ManualGuide.for(item(.systemExtension, .systemExtensions)).url, ManualGuide.loginItems)
        XCTAssertEqual(ManualGuide.for(item(.unknown, .profiles)).url, ManualGuide.profiles)
        XCTAssertEqual(ManualGuide.for(item(.unknown, .privacy)).url, ManualGuide.privacy)
        XCTAssertNil(ManualGuide.for(item(.kernelExtension, .systemExtensions)).url, "only the vendor's uninstaller")
    }
}

// MARK: - Failures in words (1.2.1)

final class QueueFailureHintTests: XCTestCase {
    func testAnotherAppsContainerAsksForFullDiskAccess() {
        let failed = QueueItem.Status.failed("stopped at: /bin/mv -- /Users/x/Library/Containers/ru.if.radio.mac /Users/x/q/ (exit 1)")
        let hint = QueueFailureHint.explain(failed)
        XCTAssertEqual(hint?.settingsURL, QueueFailureHint.fullDiskAccessURL)
        XCTAssertEqual(hint?.obsolete, false)
        XCTAssertNil(QueueFailureHint.explain(.failed("service still loaded after bootout")), "unknown reasons stay as they are")
    }

    @MainActor
    func testFailedItemsCanBeRetriedOrRemovedWithoutTouchingTheRest() async {
        let local = StubBatch()
        let a = ActionRequest.leftovers(bundleID: "org.a.app"), b = ActionRequest.leftovers(bundleID: "org.b.app")
        local.failures = [a: "stopped at: /bin/mv -- /Users/x/Library/Containers/org.a.app (exit 1)"]
        let queue = QueueModel(local: local, storeURL: nil)
        queue.add([QueueItem(target: .leftovers(bundleID: "org.a.app"), title: "a", origin: "x", action: a),
                   QueueItem(target: .leftovers(bundleID: "org.b.app"), title: "b", origin: "x", action: b)])
        await queue.execute()
        XCTAssertEqual(queue.items.map(\.isProblem), [true, false])
        queue.retryProblems()
        XCTAssertEqual(queue.items.map(\.status), [.pending, .done], "only the failed one is open again")
        XCTAssertNil(queue.outcomes[queue.items[0].id])
        local.failures = [:]
        await queue.execute()
        XCTAssertEqual(queue.items.map(\.status), [.done, .done])
        queue.clearProblems()
        XCTAssertEqual(queue.items.count, 2, "nothing failed — nothing removed")
    }

    func testNothingLeftToDoIsObsolete() {
        XCTAssertEqual(QueueFailureHint.explain(.refused("no leftovers"))?.obsolete, true)
        // Kit 0.14 preflight refusals: nothing ran, the hint says what to do.
        let access = QueueFailureHint.explain(.refused("preflight: needs Full Disk Access — 1 of 4 step(s) cannot run, nothing changed"))
        XCTAssertEqual(access?.settingsURL, QueueFailureHint.fullDiskAccessURL)
        XCTAssertEqual(access?.obsolete, false)
        XCTAssertNotNil(QueueFailureHint.explain(.refused("preflight: a file is locked (immutable flag) — 1 of 1 step(s) cannot run, nothing changed")))
        XCTAssertNil(QueueFailureHint.explain(.refused("preflight: a file is locked (immutable flag) — x"))?.settingsURL)
        XCTAssertNotNil(QueueFailureHint.explain(.refused("preflight: needs root — 1 of 2 step(s) cannot run, nothing changed")))
        XCTAssertEqual(QueueFailureHint.explain(.refused("preflight: already gone — 1 of 2 step(s) cannot run, nothing changed"))?.obsolete, true)
        XCTAssertNil(QueueFailureHint.explain(.refused("app present (running)")))
        XCTAssertNil(QueueFailureHint.explain(.done))
    }
}

