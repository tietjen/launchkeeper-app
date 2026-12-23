//
//  UpdatesModelTests.swift
//  AppCoreTests — the update check's model: local facts first, the sources
//  only on request, and an answer that counts only for the app it was
//  given for. Nothing here asks a server or reads the real Mac.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

@MainActor
final class UpdatesModelTests: XCTestCase {
    nonisolated static let alpha = AppIdentity(bundleIdentifier: "com.vendor.alpha", name: "Alpha",
                                               path: "/Applications/Alpha.app", version: "1.0")
    nonisolated static let beta = AppIdentity(bundleIdentifier: "org.other.beta", name: "Beta",
                                              path: "/Applications/Beta.app", version: "2.0")
    nonisolated static let gamma = AppIdentity(bundleIdentifier: "net.none.gamma", name: "Gamma",
                                               path: "/Applications/Gamma.app", version: "3.0")

    /// Alpha has a feed, Beta a cask, Gamma nothing.
    nonisolated static func facts(_ app: AppIdentity) -> AppUpdateFacts {
        switch app.bundleIdentifier {
        case "com.vendor.alpha": return AppUpdateFacts(app: app, feed: "https://alpha.example/feed.xml", hasUpdateKey: true)
        case "org.other.beta": return AppUpdateFacts(app: app, cask: "beta", caskVersion: app.version)
        default: return AppUpdateFacts(app: app)
        }
    }

    typealias Counter = AppsModelTests.Counter

    /// A value the detached sources read and the test changes.
    final class Carrier<T>: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: T
        init(_ value: T) { stored = value }
        var value: T {
            get { lock.lock(); defer { lock.unlock() }; return stored }
            set { lock.lock(); stored = newValue; lock.unlock() }
        }
    }

    /// Sources that answer from memory: Alpha has 1.1 on offer, Beta is current.
    nonisolated static func sources(checks: Counter = Counter()) -> UpdatesModel.Sources {
        UpdatesModel.Sources(
            plan: { apps in
                XCTAssertFalse(Thread.isMainThread)
                return apps.map { app in
                    let fact = facts(app)
                    var status = AppUpdateStatus(facts: fact, state: fact.source == .unknown ? .noSource : .notChecked)
                    status.asks = fact.source == .sparkle ? "alpha.example" : fact.source == .homebrew ? "formulae.brew.sh" : nil
                    return status
                }
            },
            check: { facts in
                XCTAssertFalse(Thread.isMainThread)
                checks.increment()
                return facts.map { fact in
                    switch fact.source {
                    case .sparkle:
                        var status = AppUpdateStatus(facts: fact, state: .available)
                        status.available = "1.1"
                        status.verification = .passed
                        return status
                    case .homebrew: return AppUpdateStatus(facts: fact, state: .current)
                    default: return AppUpdateStatus(facts: fact, state: .noSource)
                    }
                }
            },
            now: { Date(timeIntervalSince1970: 1_800_000_000) })
    }

    func testPreparingReadsLocalFactsAndAsksNobody() async {
        let checks = Counter()
        let model = UpdatesModel(sources: Self.sources(checks: checks))
        XCTAssertFalse(model.prepared)
        await model.prepare([Self.alpha, Self.beta, Self.gamma])
        XCTAssertTrue(model.prepared)
        XCTAssertEqual(checks.value, 0, "the sources are asked only on request")
        XCTAssertNil(model.checkedAt)
        XCTAssertEqual(model.plan, UpdatePlan(asked: 2, withoutSource: 1, hosts: ["alpha.example", "formulae.brew.sh"]))
        XCTAssertEqual(model.status(for: Self.alpha)?.state, .notChecked)
        XCTAssertEqual(model.status(for: Self.gamma)?.state, .noSource)
        XCTAssertEqual(model.availableCount, 0)
    }

    func testACheckFillsInTheAnswers() async {
        let model = UpdatesModel(sources: Self.sources())
        await model.prepare([Self.alpha, Self.beta, Self.gamma])
        await model.check()
        XCTAssertEqual(model.checkedAt, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertFalse(model.isChecking)
        XCTAssertTrue(model.hasUpdate(Self.alpha))
        XCTAssertEqual(model.status(for: Self.alpha)?.available, "1.1")
        XCTAssertFalse(model.hasUpdate(Self.beta))
        XCTAssertEqual([model.availableCount, model.currentCount, model.unansweredCount], [1, 1, 0])
        XCTAssertEqual(model.plan.withoutSource, 1, "the plan still counts after a check")
    }

    /// The app list is read again (new signatures, a new app): answers
    /// for apps that did not change stay.
    func testPreparingAgainKeepsAnswersOfUnchangedApps() async {
        let model = UpdatesModel(sources: Self.sources())
        await model.prepare([Self.alpha, Self.beta])
        await model.check()
        model.onlyAvailable = true
        await model.prepare([Self.alpha, Self.beta, Self.gamma])
        XCTAssertTrue(model.hasUpdate(Self.alpha))
        XCTAssertEqual(model.status(for: Self.beta)?.state, .current)
        XCTAssertEqual(model.status(for: Self.gamma)?.state, .noSource)
        XCTAssertTrue(model.onlyAvailable)
    }

    /// The user updated Alpha: the old "1.0 → 1.1" must not stick to 1.1.
    func testAnAnswerCountsOnlyForTheVersionItWasGivenFor() async {
        let model = UpdatesModel(sources: Self.sources())
        await model.prepare([Self.alpha, Self.beta])
        await model.check()
        model.onlyAvailable = true
        var updated = Self.alpha
        updated.version = "1.1"
        XCTAssertNil(model.status(for: updated), "before the list is read again: nothing is claimed")
        XCTAssertFalse(model.hasUpdate(updated))
        await model.prepare([updated, Self.beta])
        XCTAssertEqual(model.status(for: updated)?.state, .notChecked)
        XCTAssertEqual(model.status(for: Self.beta)?.state, .current, "Beta's answer stays")
        XCTAssertEqual(model.availableCount, 0)
        XCTAssertFalse(model.onlyAvailable, "a filter that would hide every app is taken off — its switch is greyed out")
        // Another app at the same path inherits nothing either.
        let other = AppIdentity(bundleIdentifier: "com.else.app", name: "Alpha", path: Self.alpha.path, version: "1.0")
        await model.prepare([Self.alpha])
        await model.check()
        XCTAssertNil(model.status(for: other))
        XCTAssertNil(model.status(for: nil))
    }

    /// Waits until the model's check is under way; fails instead of hanging.
    private func waitForCheck(_ model: UpdatesModel, gate: DispatchSemaphore) async {
        for _ in 0..<100_000 where !model.isChecking { await Task.yield() }
        if !model.isChecking {
            XCTFail("the check never started")
            gate.signal()
        }
    }

    func testASecondCheckWhileOneRunsIsIgnored() async {
        let checks = Counter()
        let gate = DispatchSemaphore(value: 0)
        var sources = Self.sources(checks: checks)
        let answer = sources.check
        sources.check = { facts in gate.wait(); return answer(facts) }
        let model = UpdatesModel(sources: sources)
        await model.check()
        XCTAssertEqual(checks.value, 0, "nothing prepared, nothing asked")
        await model.prepare([Self.alpha])
        async let first: Void = model.check()
        await waitForCheck(model, gate: gate)
        await model.check()                          // returns at once: one is running
        gate.signal()
        await first
        XCTAssertEqual(checks.value, 1)
    }

    /// Review: an update often leaves the shown version alone — a new
    /// build (Sparkle compares builds), a new cask revision.
    func testAnAnswerDoesNotOutliveAChangedBuildOrCaskVersion() async {
        let builds = Carrier(["1.0": "100"])
        let sources = UpdatesModel.Sources(
            plan: { apps in apps.map { AppUpdateStatus(facts: AppUpdateFacts(app: $0, build: builds.value["1.0"],
                                                                         feed: "https://alpha.example/f", hasUpdateKey: true),
                                                     state: .notChecked) } },
            check: { $0.map { var status = AppUpdateStatus(facts: $0, state: .available); status.available = "1.0"; return status } })
        let model = UpdatesModel(sources: sources)
        await model.prepare([Self.alpha])
        await model.check()
        XCTAssertTrue(model.hasUpdate(Self.alpha))
        builds.value = ["1.0": "101"]                    // updated: same version, new build
        await model.prepare([Self.alpha])
        XCTAssertEqual(model.status(for: Self.alpha)?.state, .notChecked)
    }

    /// Review: the app list is read again while a check runs. The answers
    /// land on the new list — and only on apps that are still the ones asked about.
    func testAnswersLandOnTheListAsItIsWhenTheyArrive() async {
        let gate = DispatchSemaphore(value: 0)
        var sources = Self.sources()
        let answer = sources.check
        sources.check = { facts in gate.wait(); return answer(facts) }
        let model = UpdatesModel(sources: sources)
        await model.prepare([Self.alpha, Self.beta])
        async let running: Void = model.check()
        await waitForCheck(model, gate: gate)
        var updated = Self.alpha
        updated.version = "1.1"
        await model.prepare([updated, Self.beta, Self.gamma])     // list read again meanwhile
        gate.signal()
        await running
        XCTAssertEqual(model.status(for: updated)?.state, .notChecked, "asked about 1.0 — says nothing about 1.1")
        XCTAssertEqual(model.status(for: Self.beta)?.state, .current)
        XCTAssertEqual(model.status(for: Self.gamma)?.state, .noSource, "the new app has its row")
        XCTAssertEqual(model.availableCount, 0, "no count without a row behind it")
        XCTAssertEqual(model.notCheckedCount, 1, "and the summary can say what the check did not cover")
    }

    func testOnlyPlainPublicHttpsLinksAreOpened() {
        XCTAssertNotNil(UpdateLinks.web("https://vendor.example/notes.html"))
        for bad in ["http://vendor.example/n", "https://user:pw@vendor.example/n", "https://apple.com%2F.evil.example/x",
                    "https://%5Bapple.com%5D%28https%3A%2F%2Fevil.example%29.evil.example/n", "https://a%E2%80%AEb.example/",
                    "https://localhost/n", "https://192.168.1.1/n", "file:///etc/passwd", "javascript:alert(1)",
                    "https://vendor.example/" + String(repeating: "a", count: 2100)] {
            XCTAssertNil(UpdateLinks.web(bad), bad)
        }
        XCTAssertNotNil(UpdateLinks.store("macappstore://apps.apple.com/app/id545519333"))
        for bad in ["macappstore://apps.apple.com/app/id", "macappstore://apps.apple.com/app/id12?x=1",
                    "macappstore://u@apps.apple.com/app/id12", "macappstore://apps.apple.com/app/id١٢",
                    "https://apps.apple.com/app/id12", "macappstore://evil.example/app/id12"] {
            XCTAssertNil(UpdateLinks.store(bad), bad)
        }
    }

    /// The overview speaks of updates only after a check the user started.
    func testTheOverviewNamesUpdatesOnlyAfterACheck() {
        var input = OverviewInput()
        input.updatesAvailable = 3
        XCTAssertFalse(OverviewSummary.build(from: input).todo.contains { $0.kind == .updates })
        input.updatesChecked = Date(timeIntervalSince1970: 1_800_000_000)
        let tile = OverviewSummary.build(from: input).todo.first { $0.kind == .updates }
        XCTAssertEqual(tile?.value, "3")
        XCTAssertEqual(tile?.destination, .view(.apps))
        input.updatesAvailable = 0
        XCTAssertFalse(OverviewSummary.build(from: input).todo.contains { $0.kind == .updates })
    }
}
