//
//  QuarantineDueTests.swift
//  AppCoreTests — the quarantine's sizes, its due entries and the bulk
//  delete (1.5.0, kit 0.16). Everything runs in a temporary directory.
//

import XCTest
import LaunchKeeperKit
@testable import AppCore

@MainActor
final class QuarantineDueTests: XCTestCase {
    private var base = ""
    private var userRoot: String { base + "/user" }
    private var systemRoot: String { base + "/system" }
    private let now = ISO8601DateFormatter().date(from: "2026-12-15T12:00:00Z")!

    override func setUpWithError() throws {
        base = FileManager.default.temporaryDirectory.appendingPathComponent("lk-app-due-\(UUID().uuidString)").path
        try FileManager.default.createDirectory(atPath: userRoot, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(atPath: systemRoot, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: base)
    }

    /// Writes an entry that holds one file of `bytes` (or nothing for 0).
    @discardableResult
    private func entry(_ name: String, in root: String, created: String, bytes: Int = 1000,
                       status: String = "applied-ok") throws -> QuarantineManifest {
        let store = QuarantineStore(root: root)
        let quarantined = store.quarantinedPath(name, original: "/Library/x.plist")
        let manifest = QuarantineManifest(name: name, kind: "remove", createdAt: created, toolVersion: "0.16.0",
                                          packageIdentifier: nil, version: nil,
                                          moves: [QuarantineMove(original: "/Library/x.plist", quarantined: quarantined, kind: "file")],
                                          receiptCopies: [], forgot: false, status: status, notes: ["com.vendor.x"])
        XCTAssertNil(store.write(manifest))
        if bytes > 0 {
            try FileManager.default.createDirectory(atPath: (quarantined as NSString).deletingLastPathComponent,
                                                    withIntermediateDirectories: true)
            try Data(repeating: 7, count: bytes).write(to: URL(fileURLWithPath: quarantined))
        }
        return manifest
    }

    /// An update that was undone holds the newer version the swap put into
    /// the entry — it is not "only the protocol", and its space counts.
    func testAnUndoneUpdateStillHoldsAnApp() throws {
        let store = QuarantineStore(root: userRoot)
        let name = "2026-12-01-100000Z-update-com.vendor.x"
        let quarantined = store.quarantinedPath(name, original: "/Applications/X.app")
        func manifest(kind: String) -> QuarantineManifest {
            QuarantineManifest(name: name, kind: kind, createdAt: "2026-12-01T10:00:00Z", toolVersion: "0.21.0",
                               packageIdentifier: nil, version: "1.0",
                               moves: [QuarantineMove(original: "/Applications/X.app", quarantined: quarantined, kind: "directory")],
                               receiptCopies: [], forgot: false, status: "restored", notes: ["com.vendor.x"])
        }
        let model = model()
        XCTAssertEqual(model.holding(of: manifest(kind: "update")), .restored, "nothing lies in the entry yet")
        try FileManager.default.createDirectory(atPath: quarantined, withIntermediateDirectories: true)
        XCTAssertTrue(QuarantineModel.holdsSwappedVersion(manifest(kind: "update")))
        XCTAssertEqual(model.holding(of: manifest(kind: "update")), .complete)
        // Any other restored entry stays what it was: the protocol of a move back.
        XCTAssertFalse(QuarantineModel.holdsSwappedVersion(manifest(kind: "remove")))
        XCTAssertEqual(model.holding(of: manifest(kind: "remove")), .restored)
    }

    private func model() -> QuarantineModel {
        let model = QuarantineModel(roots: [userRoot, systemRoot], expiry: QuarantineExpiry(home: base))
        let now = self.now
        model.now = { now }
        model.reload()
        return model
    }

    func testDueIsOldEnoughAndStillHoldingFiles() throws {
        try entry("2026-09-01-100000Z-remove-old", in: userRoot, created: "2026-09-01T10:00:00Z")
        try entry("2026-09-02-100000Z-remove-old-empty", in: userRoot, created: "2026-09-02T10:00:00Z", bytes: 0)
        try entry("2026-09-03-100000Z-remove-old-restored", in: userRoot, created: "2026-09-03T10:00:00Z", status: "restored")
        try entry("2026-09-04-100000Z-remove-old-system", in: systemRoot, created: "2026-09-04T10:00:00Z")
        try entry("2026-12-01-100000Z-remove-young", in: userRoot, created: "2026-12-01T10:00:00Z")
        let model = model()
        XCTAssertEqual(model.suggestAfterDays, 90)
        XCTAssertEqual(model.dueEntries.map(\.name),
                       ["2026-09-04-100000Z-remove-old-system", "2026-09-01-100000Z-remove-old"])
        XCTAssertEqual(model.age(of: model.dueEntries[1]), 105)
    }

    func testTheThresholdIsSharedAndZeroSwitchesTheSuggestionOff() throws {
        try entry("2026-12-01-100000Z-remove-young", in: userRoot, created: "2026-12-01T10:00:00Z")
        let model = model()
        XCTAssertTrue(model.dueEntries.isEmpty)
        XCTAssertNil(model.setSuggestAfterDays(10))
        XCTAssertEqual(model.dueEntries.count, 1)
        XCTAssertEqual(QuarantineExpiry(home: base).suggestAfterDays, 10, "the CLI reads the same file")
        XCTAssertNil(model.setSuggestAfterDays(0))
        XCTAssertTrue(model.dueEntries.isEmpty)
        XCTAssertNotNil(model.setSuggestAfterDays(-5))
        XCTAssertEqual(model.suggestAfterDays, 0)
    }

    func testSizesAreMeasuredAndSummedOnlyOnceAllAreKnown() async throws {
        let first = try entry("2026-12-01-100000Z-remove-a", in: userRoot, created: "2026-12-01T10:00:00Z", bytes: 200_000)
        let second = try entry("2026-12-02-100000Z-remove-b", in: systemRoot, created: "2026-12-02T10:00:00Z", bytes: 50_000)
        let model = model()
        XCTAssertNil(model.size(of: first))
        XCTAssertNil(model.totalSize(of: model.entries), "no sum from half the numbers")
        await model.measure()
        XCTAssertFalse(model.measuring)
        let a = try XCTUnwrap(model.size(of: first))
        let b = try XCTUnwrap(model.size(of: second))
        XCTAssertTrue(a.complete && b.complete)
        XCTAssertGreaterThanOrEqual(a.bytes, 200_000)
        XCTAssertEqual(model.totalSize(of: model.entries)?.bytes, a.bytes + b.bytes)
        // A purged entry takes its size with it.
        try FileManager.default.removeItem(atPath: userRoot + "/" + first.name)
        model.reload()
        XCTAssertNil(model.size(of: first))
        XCTAssertEqual(model.totalSize(of: model.entries)?.bytes, b.bytes)
    }

    func testTheHelperIsAskedOnlyForWhatTheUserCouldNotReadAndOnlyForItsOwnStore() async throws {
        try XCTSkipIf(geteuid() == 0, "root reads everything")
        let own = try entry("2026-12-01-100000Z-remove-own", in: userRoot, created: "2026-12-01T10:00:00Z")
        let system = try entry("2026-12-02-100000Z-remove-sys", in: systemRoot, created: "2026-12-02T10:00:00Z")
        let asked = Counter()
        let exact = EntrySize(bytes: 9_000_000, files: 42, complete: true)
        let reader: @Sendable () -> [String: EntrySize]? = {
            asked.bump()
            // A helper answering for a name outside its store must not be believed.
            return [system.name: exact, own.name: EntrySize(bytes: 1, files: 1, complete: true)]
        }
        let model = model()
        model.systemSizeReader = reader
        await model.measure()
        XCTAssertEqual(asked.value, 0, "everything was readable — no helper call")
        let locked = systemRoot + "/" + system.name + "/files/Library"
        chmod(locked, 0o000)
        defer { chmod(locked, 0o700) }
        await model.measure()
        XCTAssertEqual(asked.value, 1)
        XCTAssertEqual(model.size(of: system), exact)
        XCTAssertNotEqual(model.size(of: own)?.bytes, 1)
        // Without a helper the lower bound stays, marked as one.
        model.systemSizeReader = { nil }
        await model.measure()
        XCTAssertEqual(model.size(of: system)?.complete, false)
        XCTAssertEqual(model.totalSize(of: model.entries)?.complete, false)
    }

    func testAnOwnEntryOnlyRootCanDeleteIsDueButNotSweepable() async throws {
        try XCTSkipIf(geteuid() == 0, "root deletes everything")
        let plain = try entry("2026-09-01-100000Z-remove-plain", in: userRoot, created: "2026-09-01T10:00:00Z")
        let stuck = try entry("2026-09-02-100000Z-remove-stuck", in: userRoot, created: "2026-09-02T10:00:00Z")
        let system = try entry("2026-09-03-100000Z-remove-system", in: systemRoot, created: "2026-09-03T10:00:00Z")
        // A folder the user cannot write into: `rm -rf` as the user would stop there.
        let locked = userRoot + "/" + stuck.name + "/files/Library"
        chmod(locked, 0o500)
        defer { chmod(locked, 0o700) }
        let model = model()
        XCTAssertEqual(model.sweepableEntries.count, 3, "before the measurement nothing is known to be stuck")
        await model.measure()
        XCTAssertEqual(model.needsTerminal, [stuck.name])
        XCTAssertEqual(model.dueEntries.count, 3, "it stays listed as due")
        XCTAssertEqual(Set(model.sweepableEntries.map(\.name)), [plain.name, system.name])
    }

    func testAHelperAnswerThatIsOnlyALowerBoundReplacesNothing() async throws {
        try XCTSkipIf(geteuid() == 0, "root reads everything")
        let system = try entry("2026-12-02-100000Z-remove-sys", in: systemRoot, created: "2026-12-02T10:00:00Z")
        let locked = systemRoot + "/" + system.name + "/files/Library"
        chmod(locked, 0o000)
        defer { chmod(locked, 0o700) }
        let model = model()
        // The helper ran out of time: zero and incomplete must not hide what the user could count.
        model.systemSizeReader = { [system.name: EntrySize(bytes: 0, files: 0, complete: false)] }
        await model.measure()
        let size = try XCTUnwrap(model.size(of: system))
        XCTAssertFalse(size.complete)
        XCTAssertGreaterThan(size.bytes, 0)
    }

    func testMeasurementsDoNotPileUp() async throws {
        try entry("2026-12-01-100000Z-remove-a", in: userRoot, created: "2026-12-01T10:00:00Z")
        let model = model()
        async let first: Void = model.measure()
        async let second: Void = model.measure()
        async let third: Void = model.measure()
        _ = await (first, second, third)
        XCTAssertFalse(model.measuring)
        XCTAssertEqual(model.sizes.count, 1)
    }

    func testSizeAgeAndThresholdInWords() {
        XCTAssertEqual(QuarantineText.size(nil), "…")
        XCTAssertFalse(QuarantineText.size(EntrySize(bytes: 2_000_000, files: 1, complete: true)).contains("mind."))
        XCTAssertTrue(QuarantineText.size(EntrySize(bytes: 2_000_000, files: 1, complete: false)).hasPrefix("mind. "))
        XCTAssertEqual(QuarantineText.age(nil), "")
        XCTAssertEqual(QuarantineText.age(1), "1 Tag alt")
        XCTAssertEqual(QuarantineText.age(104), "104 Tage alt")
        XCTAssertEqual(QuarantineText.threshold(0), "nie")
        XCTAssertEqual(QuarantineText.threshold(90), "nach 90 Tagen")
    }

    // MARK: sweep

    func testSweepPurgesOwnEntriesOneByOneAndSystemEntriesAsOneBatch() {
        let local = RecordingStub(answer: { _ in ActionOutcome(state: .done, steps: [], messages: [], undo: nil) })
        let helper = BatchStub(answer: { _ in ActionOutcome(state: .done, steps: [], messages: [], undo: nil) })
        let result = QuarantineSweep(local: local, privileged: helper).run([
            .init(name: "a", system: false), .init(name: "s1", system: true),
            .init(name: "b", system: false), .init(name: "s2", system: true),
        ])
        XCTAssertEqual(local.requests, [.purge(quarantine: "a", system: false), .purge(quarantine: "b", system: false)])
        XCTAssertEqual(helper.batches, [[.purge(quarantine: "s1", system: true), .purge(quarantine: "s2", system: true)]])
        XCTAssertTrue(local.applied.allSatisfy { $0 } && helper.applied.allSatisfy { $0 })
        XCTAssertEqual(result.deleted, ["a", "b", "s1", "s2"])
        XCTAssertTrue(result.problems.isEmpty)
        XCTAssertFalse(result.authorizationDenied)
    }

    func testSweepKeepsWhatFailedWithItsReason() {
        let local = RecordingStub(answer: { request in
            request == .purge(quarantine: "a", system: false)
                ? ActionOutcome(state: .refused("needs root"), steps: [], messages: [], undo: nil)
                : ActionOutcome(state: .done, steps: [], messages: [], undo: nil)
        })
        let helper = BatchStub(answer: { _ in ActionOutcome(state: .failed("rm stopped"), steps: [], messages: [], undo: nil) })
        let result = QuarantineSweep(local: local, privileged: helper).run([
            .init(name: "a", system: false), .init(name: "b", system: false), .init(name: "s", system: true),
        ])
        XCTAssertEqual(result.deleted, ["b"])
        XCTAssertEqual(result.problems, [.init(name: "a", reason: "needs root"), .init(name: "s", reason: "rm stopped")])
    }

    func testADeletionThatStoppedHalfwayKeepsTheEnginesNoteOnWhatIsLeft() {
        let local = RecordingStub(answer: { _ in
            ActionOutcome(state: .failed("rm: Operation not permitted"), steps: [],
                          messages: ["3 path(s) of remove (applied-ok) — deleting for good", "rm: Operation not permitted",
                                     "partly deleted: the rest is still at /q/a and no longer listed — delete it in Finder"],
                          undo: nil)
        })
        let result = QuarantineSweep(local: local, privileged: nil).run([.init(name: "a", system: false)])
        XCTAssertEqual(result.problems.first?.notes,
                       ["partly deleted: the rest is still at /q/a and no longer listed — delete it in Finder"])
    }

    func testACancelledAuthenticationLeavesTheSystemEntriesAndSaysSo() {
        let local = RecordingStub(answer: { _ in ActionOutcome(state: .done, steps: [], messages: [], undo: nil) })
        let helper = BatchStub(answer: { _ in
            var outcome = ActionOutcome(state: .refused("cancelled"), steps: [], messages: [], undo: nil)
            outcome.authorizationDenied = true
            return outcome
        })
        let result = QuarantineSweep(local: local, privileged: helper).run([
            .init(name: "a", system: false), .init(name: "s", system: true),
        ])
        XCTAssertEqual(result.deleted, ["a"])
        XCTAssertTrue(result.authorizationDenied)
        XCTAssertTrue(result.problems.isEmpty, "a cancelled dialog is no failure of the entry")
    }

    func testWithoutAHelperSystemEntriesStayAndNoBatchIsEmpty() {
        let local = RecordingStub(answer: { _ in ActionOutcome(state: .done, steps: [], messages: [], undo: nil) })
        let none = QuarantineSweep(local: local, privileged: nil).run([.init(name: "s", system: true)])
        XCTAssertTrue(none.deleted.isEmpty)
        XCTAssertEqual(none.problems.map(\.name), ["s"])
        // Only own entries: the helper is not called at all (no Touch ID for nothing).
        let helper = BatchStub(answer: { _ in ActionOutcome(state: .done, steps: [], messages: [], undo: nil) })
        _ = QuarantineSweep(local: local, privileged: helper).run([.init(name: "a", system: false)])
        XCTAssertTrue(helper.batches.isEmpty)
    }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    func bump() { lock.lock(); count += 1; lock.unlock() }
}

private final class RecordingStub: ActionPerforming, @unchecked Sendable {
    private(set) var requests: [ActionRequest] = []
    private(set) var applied: [Bool] = []
    private let answer: (ActionRequest) -> ActionOutcome
    init(answer: @escaping (ActionRequest) -> ActionOutcome) { self.answer = answer }
    func perform(_ request: ActionRequest, apply: Bool) -> ActionOutcome {
        requests.append(request); applied.append(apply)
        return answer(request)
    }
}

private final class BatchStub: BatchPerforming, @unchecked Sendable {
    private(set) var batches: [[ActionRequest]] = []
    private(set) var applied: [Bool] = []
    private let answer: (ActionRequest) -> ActionOutcome
    init(answer: @escaping (ActionRequest) -> ActionOutcome) { self.answer = answer }
    func performBatch(_ requests: [ActionRequest], apply: Bool, shouldContinue: @escaping @Sendable () -> Bool,
                      progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome] {
        batches.append(requests); applied.append(apply)
        return requests.map(answer)
    }
}
