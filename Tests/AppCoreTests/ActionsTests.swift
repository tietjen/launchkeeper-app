//
//  ActionsTests.swift
//  AppCoreTests — the action flow: plan first, execute only without admin
//  steps, refusals shown, sudo refused by the runner, next steps carry the
//  request by stable key.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit
import HelperShared

/// Answers plan and execute with fixed outcomes and records the calls.
final class StubPerformer: ActionPerforming, @unchecked Sendable {
    var planned: ActionOutcome
    var executed: ActionOutcome
    private(set) var calls: [Bool] = []

    init(planned: ActionOutcome, executed: ActionOutcome) {
        self.planned = planned
        self.executed = executed
    }

    func perform(_ request: ActionRequest, apply: Bool) -> ActionOutcome {
        calls.append(apply)
        return apply ? executed : planned
    }
}

@MainActor
final class ActionsTests: XCTestCase {
    private func step(_ command: String, admin: Bool = false) -> ActionOutcome.Step {
        ActionOutcome.Step(id: 0, command: command, description: "x", needsAdmin: admin)
    }

    func testPlanThenExecute() async {
        let stub = StubPerformer(
            planned: ActionOutcome(state: .planned, steps: [step("/bin/launchctl disable gui/501/x")], messages: [], undo: "launchkeeper enable x"),
            executed: ActionOutcome(state: .done, steps: [], messages: ["verified"], undo: "launchkeeper enable x"))
        let model = ActionModel(request: .remediation(operation: "disable", key: "x"), performer: stub)
        await model.plan()
        XCTAssertTrue(model.canExecute)
        XCTAssertEqual(stub.calls, [false], "planning is a dry-run")
        await model.execute()
        XCTAssertEqual(stub.calls, [false, true])
        guard case .finished(let outcome) = model.phase else { return XCTFail("\(model.phase)") }
        XCTAssertEqual(outcome.state, .done)
    }

    func testAdminStepsAndRefusalsCannotBeExecuted() async {
        let admin = StubPerformer(
            planned: ActionOutcome(state: .planned, steps: [step("/usr/bin/sudo launchctl disable system/x", admin: true)],
                                   messages: [], undo: nil),
            executed: ActionOutcome(state: .done, steps: [], messages: [], undo: nil))
        let adminModel = ActionModel(request: .remediation(operation: "disable", key: "x"), performer: admin)
        await adminModel.plan()
        XCTAssertFalse(adminModel.canExecute, "the app never runs a sudo step")
        await adminModel.execute()
        XCTAssertEqual(admin.calls, [false], "execute is a no-op without permission")

        let refused = StubPerformer(planned: ActionOutcome(state: .refused("Apple"), steps: [], messages: [], undo: nil),
                                    executed: ActionOutcome(state: .done, steps: [], messages: [], undo: nil))
        let refusedModel = ActionModel(request: .remediation(operation: "remove", key: "com.apple.x"), performer: refused)
        await refusedModel.plan()
        XCTAssertFalse(refusedModel.canExecute)
    }

    func testABlockedPlanIsShownButCannotBeExecuted() async {
        // Kit 0.14: the engine's dry-run comes back "planned" with findings.
        let plan = [PlannedCommand(command: "/bin/mkdir", arguments: ["-p", "--", "/q"], description: "quarantine directory"),
                    PlannedCommand(command: "/bin/mv", arguments: ["--", "/c", "/q/"], description: "move container")]
        let report = PreflightReport(findings: [.ok, .needsFullDiskAccess(path: "/c")])
        let outcome = ActionOutcome.from(
            status: .planned, plan: plan,
            messages: ["2 path(s), 36 KB", "preflight: step 2 — needs Full Disk Access: …", "Full Disk Access: System Settings …",
                       "blocked: --apply refuses this plan until that is solved", "dry-run: nothing moved (add --apply)"],
            undo: nil, preflight: report)
        XCTAssertEqual(outcome.state, .planned)
        XCTAssertEqual(outcome.steps.map(\.finding), [.ok, .needsFullDiskAccess(path: "/c")])
        XCTAssertEqual(outcome.messages, ["2 path(s), 36 KB", "dry-run: nothing moved (add --apply)"],
                       "the CLI's preflight lines are the steps' findings here")
        XCTAssertEqual(outcome.blocker, report.refusal)
        XCTAssertTrue(outcome.needsFullDiskAccess)
        XCTAssertNotNil(PreflightText.describe(outcome.steps[1].finding))
        XCTAssertNil(PreflightText.describe(.ok))

        let performer = StubPerformer(planned: outcome, executed: ActionOutcome(state: .done, steps: [], messages: [], undo: nil))
        let model = ActionModel(request: .leftovers(bundleID: "com.vendor.app"), performer: performer)
        await model.plan()
        XCTAssertFalse(model.canExecute)
        XCTAssertNotNil(model.blockedPlan)
        await model.execute()
        XCTAssertEqual(performer.calls, [false], "nothing is executed")

        // A warning (job still loaded) leaves the plan runnable.
        var warned = outcome
        warned.preflight = PreflightReport(findings: [.ok, .serviceStillLoaded(target: "gui/501/x")])
        XCTAssertNil(warned.blocker)
        let warnedModel = ActionModel(request: .leftovers(bundleID: "com.vendor.app"),
                                      performer: StubPerformer(planned: warned, executed: warned))
        await warnedModel.plan()
        XCTAssertTrue(warnedModel.canExecute)
        XCTAssertNil(warnedModel.blockedPlan)
    }

    func testOutcomeMappingMarksSudoStepsAndDropsDuplicateRefusalLine() {
        let outcome = ActionOutcome.from(
            status: .refused("not orphaned"),
            plan: [PlannedCommand(command: "/usr/bin/sudo", arguments: ["rm", "--", "/Library/x"], description: "delete")],
            messages: ["refused: not orphaned", "this is a hard gate — no flag bypasses it"], undo: nil)
        XCTAssertEqual(outcome.state, .refused("not orphaned"))
        XCTAssertTrue(outcome.needsAdmin)
        XCTAssertEqual(outcome.messages, ["this is a hard gate — no flag bypasses it"])
    }

    func testNoSudoRunnerRefusesSudoOnly() {
        let inner = ScriptedCommandRunner(responses: ["/bin/echo hi": CommandResult(exitCode: 0, stdout: "hi", stderr: "")])
        let runner = NoSudoRunner(inner: inner)
        XCTAssertEqual(runner.run(command: "/usr/bin/sudo", arguments: ["rm", "-rf", "/"], timeout: 1).exitCode, 126)
        XCTAssertEqual(runner.runInteractive(command: "/usr/bin/sudo", arguments: ["-v"], timeout: 1), 126)
        XCTAssertEqual(runner.run(command: "/bin/echo", arguments: ["hi"], timeout: 1).stdout, "hi")
    }

    func testAnEmptyBTMCacheIsFilledThroughTheHelperBeforeARemediationScan() {
        // Without this the engine's resolution scan ran `sfltool dumpbtm`
        // itself and macOS asked for administrator authentication — for a plan.
        final class Counter: @unchecked Sendable { var calls = 0 }
        let counter = Counter()
        let cache = BTMDumpCache()
        let performer = EnginePerformer(
            btmCache: cache,
            presence: { AppPresenceSources(installed: [], launchServices: { _ in nil }, spotlight: { _ in nil }) },
            quietBTM: { counter.calls += 1; return .dump("from the helper") },
            runner: ScriptedCommandRunner(responses: [:]))
        _ = performer.perform(.remediation(operation: "disable", key: "no.such.entry"), apply: false)
        XCTAssertEqual(counter.calls, 1)
        XCTAssertEqual(cache.text, "from the helper")
        // The inventory's flag is the inventory's: a fresh scan waiting for the
        // helper has it cleared, and an action must not flip it (review 2026-12-12).
        XCTAssertFalse(cache.preferCached)
        // A cache with a dump is left alone, and cleanup requests never ask.
        _ = performer.perform(.remediation(operation: "disable", key: "no.such.entry"), apply: false)
        _ = performer.perform(.restore(quarantine: "no-such-entry"), apply: false)
        XCTAssertEqual(counter.calls, 1)
    }

    func testAHelperThatIsNotThereLeavesTheCacheAlone() {
        let cache = BTMDumpCache()
        let performer = EnginePerformer(
            btmCache: cache,
            presence: { AppPresenceSources(installed: [], launchServices: { _ in nil }, spotlight: { _ in nil }) },
            quietBTM: { .unavailable }, runner: ScriptedCommandRunner(responses: [:]))
        _ = performer.perform(.remediation(operation: "disable", key: "no.such.entry"), apply: false)
        XCTAssertNil(cache.text)
        // A helper that is there but did not deliver: the same — nothing invented.
        let failing = EnginePerformer(
            btmCache: cache,
            presence: { AppPresenceSources(installed: [], launchServices: { _ in nil }, spotlight: { _ in nil }) },
            quietBTM: { .failed }, runner: ScriptedCommandRunner(responses: [:]))
        _ = failing.perform(.remediation(operation: "disable", key: "no.such.entry"), apply: false)
        XCTAssertNil(cache.text)
        XCTAssertFalse(cache.preferCached)
    }

    func testCommandsAndStepsAddressByStableKey() {
        XCTAssertEqual(ActionRequest.remediation(operation: "disable", key: "cron:alice:crontab:/x -y").cliCommand(apply: true),
                       "launchkeeper disable 'cron:alice:crontab:/x -y' --apply")
        XCTAssertEqual(ActionRequest.restore(quarantine: "2026-09-26-1Z-leftovers-org.x").cliCommand(apply: false),
                       "launchkeeper quarantine restore 2026-09-26-1Z-leftovers-org.x")

        var item = BackgroundItem(key: "com.vendor.agent", displayName: "agent", type: .launchAgentUser,
                                  path: NSHomeDirectory() + "/Library/LaunchAgents/com.vendor.agent.plist",
                                  label: "com.vendor.agent", domain: .user)
        item.control = Controllability(level: .reversible, actions: ["disable", "enable"], reason: "x", mechanism: .launchd)
        XCTAssertEqual(EntrySummary.build(for: item).nextSteps.first?.action,
                       .remediation(operation: "disable", key: "com.vendor.agent"))
    }
}

// MARK: - Phase 5: routing to the helper

@MainActor
final class PrivilegedRoutingTests: XCTestCase {
    func testWorkingRemovalIsOfferedAfterDisablingAndRoutedAsSuch() {
        var item = BackgroundItem(key: "com.vendor.agent", displayName: "agent", type: .launchAgentUser,
                                  path: NSHomeDirectory() + "/Library/LaunchAgents/com.vendor.agent.plist",
                                  label: "com.vendor.agent", domain: .user)
        item.control = Controllability(level: .reversible, actions: ["disable", "enable", Controllability.removeWorking],
                                       reason: "x", mechanism: .launchd)
        let steps = EntrySummary.build(for: item).nextSteps.compactMap(\.action)
        let working = ActionRequest.remediation(operation: Controllability.removeWorking, key: "com.vendor.agent")
        XCTAssertEqual(steps.prefix(2), [.remediation(operation: "disable", key: "com.vendor.agent"), working],
                       "disabling first — the gentler step — then the quarantine")
        XCTAssertEqual(working.cliCommand(apply: true), "launchkeeper remove com.vendor.agent --working --apply")
        XCTAssertEqual(working.privileged, PrivilegedRequest(kind: .removeWorking, target: "com.vendor.agent"))
    }

    func testRequestsMapToHelperRequestsExceptLeftovers() {
        XCTAssertEqual(ActionRequest.remediation(operation: "remove", key: "k").privileged,
                       PrivilegedRequest(kind: .remove, target: "k"))
        XCTAssertEqual(ActionRequest.uninstall(package: "com.x").privileged, PrivilegedRequest(kind: .uninstall, target: "com.x"))
        XCTAssertEqual(ActionRequest.restore(quarantine: "n").privileged, PrivilegedRequest(kind: .restore, target: "n"))
        XCTAssertNil(ActionRequest.leftovers(bundleID: "org.x").privileged)
    }

    func testPurgeGoesToTheHelperOnlyForItsOwnEntriesAndIsIrreversible() async {
        // The helper deletes only entries of its root-owned store; an entry of
        // the user's quarantine that needs root stays a Terminal job.
        XCTAssertEqual(ActionRequest.purge(quarantine: "n", system: true).privileged, PrivilegedRequest(kind: .purge, target: "n"))
        XCTAssertNil(ActionRequest.purge(quarantine: "n", system: false).privileged)
        XCTAssertEqual(ActionRequest.purge(quarantine: "2026-11-01-1Z-leftovers-org.x", system: false).cliCommand(apply: true),
                       "launchkeeper quarantine purge 2026-11-01-1Z-leftovers-org.x --apply")
        XCTAssertTrue(ActionRequest.purge(quarantine: "n", system: true).isIrreversible)
        XCTAssertFalse(ActionRequest.restore(quarantine: "n").isIrreversible)

        // A root plan for a user entry: shown, never executable from the app.
        let rootPlan = ActionOutcome(state: .planned,
                                     steps: [ActionOutcome.Step(id: 0, command: "/usr/bin/sudo /bin/rm -rf -- /q/n",
                                                                description: "delete", needsAdmin: true)],
                                     messages: [], undo: nil)
        let done = ActionOutcome(state: .done, steps: [], messages: [], undo: nil)
        let model = ActionModel(request: .purge(quarantine: "n", system: false),
                                performer: StubPerformer(planned: rootPlan, executed: done),
                                privileged: StubPerformer(planned: rootPlan, executed: done))
        await model.plan()
        XCTAssertFalse(model.canExecute)
    }

    func testAdminPlansGoToTheHelperOnlyWhenItIsThere() async {
        let adminPlan = ActionOutcome(state: .planned,
                                      steps: [ActionOutcome.Step(id: 0, command: "/usr/bin/sudo launchctl disable system/x",
                                                                 description: "x", needsAdmin: true)],
                                      messages: [], undo: nil)
        let local = StubPerformer(planned: adminPlan, executed: ActionOutcome(state: .done, steps: [], messages: [], undo: nil))
        let helper = StubPerformer(planned: adminPlan,
                                   executed: ActionOutcome(state: .done, steps: [], messages: ["via helper"], undo: nil))
        let model = ActionModel(request: .remediation(operation: "disable", key: "x"), performer: local)
        await model.plan()
        XCTAssertFalse(model.canExecute, "no helper, no admin execution")
        model.privileged = helper
        XCTAssertTrue(model.canExecute)
        XCTAssertTrue(model.executesPrivileged)
        await model.execute()
        XCTAssertEqual(local.calls, [false], "the app process never executes an admin plan")
        XCTAssertEqual(helper.calls, [true])
    }

    func testHelperFailureWithoutStepsOffersHelperRepair() async {
        let adminPlan = ActionOutcome(state: .planned,
                                      steps: [ActionOutcome.Step(id: 0, command: "/usr/bin/sudo /bin/mv -- /x /q",
                                                                 description: "x", needsAdmin: true)],
                                      messages: [], undo: nil)
        let unreachable = ActionOutcome(state: .failed("helper not reachable"), steps: [], messages: [], undo: nil)
        let model = ActionModel(request: .remediation(operation: "remove", key: "x"),
                                performer: StubPerformer(planned: adminPlan, executed: adminPlan),
                                privileged: StubPerformer(planned: adminPlan, executed: unreachable))
        await model.plan()
        await model.execute()
        XCTAssertTrue(model.helperFailedBeforeRunning)

        // A failure inside the engine (steps ran) is about the entry, not the helper.
        let partial = ActionOutcome(state: .failed("mv failed"), steps: adminPlan.steps, messages: [], undo: nil)
        let engineModel = ActionModel(request: .remediation(operation: "remove", key: "x"),
                                      performer: StubPerformer(planned: adminPlan, executed: adminPlan),
                                      privileged: StubPerformer(planned: adminPlan, executed: partial))
        await engineModel.plan()
        await engineModel.execute()
        XCTAssertFalse(engineModel.helperFailedBeforeRunning)
    }

    func testHelperOutcomeMapping() {
        let outcome = ActionOutcome.from(privileged: PrivilegedOutcome(state: "error", detail: "not authorized"))
        XCTAssertEqual(outcome.state, .failed("not authorized"))
        // A cancelled Touch ID / password dialog: refused, nothing changed — not an error.
        let cancelled = ActionOutcome.from(privileged: PrivilegedOutcome(state: "refused", detail: "not authorized"))
        XCTAssertEqual(cancelled.state, .refused("Anmeldung abgebrochen oder abgelehnt — nichts geändert"))
        let done = ActionOutcome.from(privileged: PrivilegedOutcome(state: "done", steps: [["/bin/rm -- /x", "delete"]]))
        XCTAssertEqual(done.state, .done)
        XCTAssertEqual(done.steps.first?.description, "delete")
    }
}
