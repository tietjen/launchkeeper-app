//
//  UpdateInstallModelTests.swift
//  AppCoreTests — verify / update / bring back: one run at a time, a
//  result that counts only for the app it was worked out for, and the rule
//  for what LaunchKeeper offers to install itself. Nothing here downloads,
//  replaces an app or reads the real Mac.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

@MainActor
final class UpdateInstallModelTests: XCTestCase {
    typealias Carrier = UpdatesModelTests.Carrier
    nonisolated static let alpha = UpdatesModelTests.alpha
    nonisolated static let beta = UpdatesModelTests.beta

    /// Sources that answer from memory and note what they were asked.
    nonisolated static func sources(calls: Carrier<[String]> = Carrier([]),
                                    gate: DispatchSemaphore? = nil,
                                    outcome: UpdateInstallResult.Outcome? = nil) -> UpdateInstallModel.Sources {
        UpdateInstallModel.Sources(
            install: { app, mode in
                gate?.wait()
                calls.value.append("\(mode.rawValue) \(app.name)")
                var result = UpdateInstallResult(app: app, source: .sparkle,
                                                 outcome: outcome ?? (mode == .apply ? .installed : .verified))
                result.to = "1.1"
                if mode == .apply { result.quarantine = "entry-" + app.name }
                return result
            },
            undo: { entry, apply in
                calls.value.append((apply ? "undo " : "undo-plan ") + entry)
                var result = UpdateInstallResult(app: alpha, source: .sparkle, outcome: apply ? .restored : .planned)
                result.to = "1.0"
                return result
            })
    }

    func testVerifyKeepsTheResultForTheApp() async {
        let calls = Carrier<[String]>([])
        let model = UpdateInstallModel(sources: Self.sources(calls: calls))
        let result = await model.run(Self.alpha, mode: .verify)
        XCTAssertEqual(result?.outcome, .verified)
        XCTAssertEqual(calls.value, ["verify Alpha"])
        XCTAssertEqual(model.result(for: Self.alpha)?.outcome, .verified)
        XCTAssertNil(model.result(for: Self.beta))
        XCTAssertFalse(model.isBusy)
    }

    func testApplyNamesTheWayBack() async {
        let model = UpdateInstallModel(sources: Self.sources())
        let result = await model.run(Self.alpha, mode: .apply)
        XCTAssertEqual(result?.outcome, .installed)
        XCTAssertEqual(result?.quarantine, "entry-Alpha")
    }

    /// The installed result outlives the app's new version: it is the one
    /// place that names the quarantine entry.
    func testResultSurvivesTheNewVersionButNotAnotherApp() async {
        let model = UpdateInstallModel(sources: Self.sources())
        await model.run(Self.alpha, mode: .apply)
        var newer = Self.alpha
        newer.version = "1.1"
        XCTAssertEqual(model.result(for: newer)?.outcome, .installed)
        let other = AppIdentity(bundleIdentifier: "com.someone.else", name: "Alpha", path: Self.alpha.path, version: "9")
        XCTAssertNil(model.result(for: other))
    }

    func testSecondRunIsIgnoredWhileOneRuns() async {
        let calls = Carrier<[String]>([])
        let gate = DispatchSemaphore(value: 0)
        let model = UpdateInstallModel(sources: Self.sources(calls: calls, gate: gate))
        let first = Task { await model.run(Self.alpha, mode: .apply) }
        // Let the first run start and reach the gate.
        while !model.isBusy { await Task.yield() }
        XCTAssertEqual(model.job, UpdateInstallModel.Job(subject: Self.alpha.path, kind: .apply))
        let second = await model.run(Self.beta, mode: .apply)
        let undo = await model.undo(entry: "entry", apply: true)
        XCTAssertNil(second)
        XCTAssertNil(undo)
        gate.signal()
        _ = await first.value
        XCTAssertEqual(calls.value, ["apply Alpha"])
        XCTAssertFalse(model.isBusy)
    }

    func testUndoPlansFirstAndDropsTheAppsOldResult() async {
        let calls = Carrier<[String]>([])
        let model = UpdateInstallModel(sources: Self.sources(calls: calls))
        await model.run(Self.alpha, mode: .apply)
        let plan = await model.undo(entry: "entry-Alpha", apply: false)
        XCTAssertEqual(plan?.outcome, .planned)
        XCTAssertNotNil(model.result(for: Self.alpha), "a plan changes nothing")
        let done = await model.undo(entry: "entry-Alpha", apply: true)
        XCTAssertEqual(done?.outcome, .restored)
        XCTAssertNil(model.result(for: Self.alpha))
        XCTAssertEqual(model.undone["entry-Alpha"]?.outcome, .restored)
        XCTAssertEqual(calls.value, ["apply Alpha", "undo-plan entry-Alpha", "undo entry-Alpha"])
    }

    func testForget() async {
        let model = UpdateInstallModel(sources: Self.sources())
        await model.run(Self.alpha, mode: .verify)
        await model.undo(entry: "e", apply: false)
        model.forget(path: Self.alpha.path)
        model.forget(entry: "e")
        XCTAssertNil(model.result(for: Self.alpha))
        XCTAssertNil(model.undone["e"])
    }

    // MARK: - what LaunchKeeper offers to install

    /// A status as a check returns it.
    private func status(_ facts: AppUpdateFacts, source: UpdateSource, state: AppUpdateStatus.State = .available,
                        concerns: [UpdateConcern] = []) -> AppUpdateStatus {
        var status = AppUpdateStatus(facts: facts, state: state)
        status.source = source
        status.available = "1.1"
        status.concerns = concerns
        // What the kit's own judgement sets after a check.
        status.verification = !concerns.isEmpty ? .failed : state == .available ? .passed : .notAssessed
        return status
    }

    func testSparkleIsOfferedOnlyWhenThePreCheckHolds() {
        let facts = UpdatesModelTests.facts(Self.alpha)
        let good = status(facts, source: .sparkle)
        XCTAssertEqual(good.verification, .passed)
        XCTAssertTrue(UpdateInstallModel.canInstall(good))
        let unsigned = status(facts, source: .sparkle, concerns: [.noSignature])
        XCTAssertFalse(UpdateInstallModel.canInstall(unsigned))
        XCTAssertFalse(UpdateInstallModel.canInstall(status(facts, source: .sparkle, state: .current)))
    }

    func testHomebrewNeedsACaskAndTheStoreIsNeverOffered() {
        XCTAssertTrue(UpdateInstallModel.canInstall(status(UpdatesModelTests.facts(Self.beta), source: .homebrew)))
        XCTAssertFalse(UpdateInstallModel.canInstall(status(AppUpdateFacts(app: Self.beta), source: .homebrew)))
        XCTAssertFalse(UpdateInstallModel.canInstall(status(UpdatesModelTests.facts(Self.alpha), source: .appStore)))
        XCTAssertFalse(UpdateInstallModel.canInstall(status(UpdatesModelTests.facts(Self.alpha), source: .unknown)))
    }

    func testLaunchKeeperItselfIsNeverOffered() {
        let own = AppIdentity(bundleIdentifier: "de.paranoidsecurity.LaunchKeeper", name: "LaunchKeeper",
                              path: "/Applications/LaunchKeeper.app", version: "1.0")
        let facts = AppUpdateFacts(app: own, feed: "https://example.org/appcast.xml", hasUpdateKey: true)
        XCTAssertFalse(UpdateInstallModel.canInstall(status(facts, source: .sparkle)))
    }

    // MARK: - the app as it is on disk right before a run

    func testFreshTakesTheVersionFromTheBundle() {
        let fresh = UpdateInstallModel.fresh(Self.alpha, info: ["CFBundleIdentifier": "com.vendor.alpha",
                                                                "CFBundleShortVersionString": "1.1"])
        XCTAssertEqual(fresh?.version, "1.1")
        XCTAssertEqual(fresh?.path, Self.alpha.path)
    }

    func testFreshRefusesAnotherAppAtThePlace() {
        XCTAssertNil(UpdateInstallModel.fresh(Self.alpha, info: ["CFBundleIdentifier": "com.someone.else",
                                                                 "CFBundleShortVersionString": "1.0"]))
        XCTAssertNil(UpdateInstallModel.fresh(Self.alpha, info: nil))
        XCTAssertNil(UpdateInstallModel.fresh(Self.alpha, info: ["CFBundleShortVersionString": "1.0"]))
    }

    func testTheSheetsTargetIsKeptByTheModel() {
        let model = UpdateInstallModel(sources: Self.sources())
        XCTAssertNil(model.target)
        model.target = .init(app: Self.alpha, status: status(UpdatesModelTests.facts(Self.alpha), source: .sparkle))
        XCTAssertEqual(model.target?.id, Self.alpha.path)
    }
}
