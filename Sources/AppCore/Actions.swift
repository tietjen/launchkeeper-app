//
//  Actions.swift
//  AppCore — running actions from the app (Phase 4a: everything that needs
//  no administrator rights).
//
//  Every action goes through the same engines as the CLI — same gate, same
//  dry-run plan, same snapshots/quarantine, same verification, same audit
//  log. The app adds two rules on top:
//   1. It always computes the plan first (dry-run) and shows it; executing
//      is a second, explicit step.
//   2. It never runs a privileged step: a plan containing `sudo` is shown
//      but not executed, and the runner refuses `sudo` outright. Those
//      actions arrive with the privileged helper (Phase 5); until then the
//      sheet offers the Terminal command.
//

import Foundation
import Observation
import HelperShared
import LaunchKeeperKit

// MARK: - Request

/// Something the user asked the app to do.
public enum ActionRequest: Hashable, Sendable, Codable {
    /// `disable`, `enable`, `remove` or `remove-working` (kit 0.10: disable,
    /// then quarantine a working plist) for one inventory entry, by stable key.
    case remediation(operation: String, key: String)
    /// Move a gone app's leftovers into the quarantine, by bundle id.
    case leftovers(bundleID: String)
    /// Move a quarantine entry back, by name.
    case restore(quarantine: String)
    /// Delete a quarantine entry for good, by name — the one real deletion.
    /// `system` says the entry sits in the helper's root-owned store: only
    /// those go to the helper; an entry of the user's own quarantine the app
    /// deletes itself when it can (kit 0.13), otherwise the Terminal does.
    case purge(quarantine: String, system: Bool)
    /// Uninstall an installer package by its receipt, by exact package id.
    case uninstall(package: String)
    /// Nothing the app runs — the user does it by hand (`ManualGuide`);
    /// the queue ticks it off when a scan shows the change (Phase 10, step 4).
    case manual(key: String)

    /// Title of the confirmation sheet.
    public var title: String {
        switch self {
        case .remediation(let operation, _):
            switch operation {
            case "disable": return String(localized: "Deaktivieren")
            case "enable": return String(localized: "Wieder aktivieren")
            case "remove": return String(localized: "Entfernen")
            case Controllability.removeWorking: return String(localized: "In die Quarantäne verschieben")
            default: return operation
            }
        case .leftovers: return String(localized: "Reste in die Quarantäne verschieben")
        case .restore: return String(localized: "Aus der Quarantäne wiederherstellen")
        case .purge: return String(localized: "Endgültig löschen")
        case .uninstall: return String(localized: "Paket deinstallieren")
        case .manual: return String(localized: "Von Hand erledigen")
        }
    }

    /// The request as the privileged helper takes it, or `nil` when the
    /// helper does not run it (app leftovers: the presence check needs the
    /// user's LaunchServices, which a daemon does not have).
    public var privileged: PrivilegedRequest? {
        switch self {
        case .remediation(let operation, let key):
            guard let kind = PrivilegedRequest.Kind(rawValue: operation),
                  [.disable, .enable, .remove, .removeWorking].contains(kind) else { return nil }
            return PrivilegedRequest(kind: kind, target: key)
        case .restore(let name): return PrivilegedRequest(kind: .restore, target: name)
        // The helper deletes only entries it keeps itself (root-owned store).
        case .purge(let name, let system): return system ? PrivilegedRequest(kind: .purge, target: name) : nil
        case .uninstall(let id): return PrivilegedRequest(kind: .uninstall, target: id)
        case .leftovers, .manual: return nil
        }
    }

    /// The equivalent CLI command.
    /// - Parameter apply: `true` adds `--apply` (executes); `false` is the dry-run form.
    /// - Returns: A command line to paste into Terminal.
    public func cliCommand(apply: Bool) -> String {
        let base: String
        switch self {
        case .remediation(let operation, let key):
            base = operation == Controllability.removeWorking
                ? "launchkeeper remove \(EntrySummary.quote(key)) --working"
                : "launchkeeper \(operation) \(EntrySummary.quote(key))"
        case .leftovers(let id): base = "launchkeeper leftovers \(EntrySummary.quote(id))"
        case .restore(let name): base = "launchkeeper quarantine restore \(EntrySummary.quote(name))"
        case .purge(let name, _): base = "launchkeeper quarantine purge \(EntrySummary.quote(name))"
        case .uninstall(let id): base = "launchkeeper uninstall \(EntrySummary.quote(id))"
        case .manual(let key): return "launchkeeper inspect \(EntrySummary.quote(key))"
        }
        return apply ? base + " --apply" : base
    }

    /// `true` for a request whose result cannot be undone — the sheet warns
    /// and never makes its button the default (Return does not delete).
    public var isIrreversible: Bool {
        if case .purge = self { return true }
        return false
    }
}

// MARK: - Outcome

/// What an engine answered — a plan (dry-run) or the result of executing it.
public struct ActionOutcome: Equatable, Sendable {
    /// The engine's verdict.
    public enum State: Equatable, Sendable {
        /// Dry-run: nothing changed, `steps` is the plan.
        case planned
        /// Executed and verified.
        case done
        /// Executed, but a step failed or verification disagreed.
        case failed(String)
        /// The gate (or a precondition) refused — nothing ran.
        case refused(String)
    }

    /// One planned or executed step.
    public struct Step: Equatable, Sendable, Identifiable {
        /// Stable id for SwiftUI lists (position in the plan).
        public var id: Int
        /// The command line, e.g. "/bin/launchctl disable gui/501/com.vendor.agent".
        public var command: String
        /// What the step does, in the engine's words.
        public var description: String
        /// `true` when the step runs through `sudo`.
        public var needsAdmin: Bool
        /// What the kit's preflight found for this step (kit 0.14) — `.ok`
        /// when nothing stands in the way or the step was not checked.
        public var finding: PreflightFinding = .ok
    }

    /// The verdict.
    public var state: State
    /// The plan (for `.planned`) or the steps that were planned for execution.
    public var steps: [Step]
    /// The engine's notes: warnings, what stays, verification results.
    public var messages: [String]
    /// How to undo, when there is a way.
    public var undo: String?
    /// `true` when the helper refused because the user cancelled or failed
    /// the authentication — the queue then runs nothing else (review S2).
    public var authorizationDenied = false
    /// `true` when the run could not even be handed to the helper (no
    /// authorization could be set up) — certainly nothing ran. The history
    /// then says "refused", not "failed".
    public var neverStarted = false

    /// `true` when any step needs administrator rights — the app does not execute those (yet).
    public var needsAdmin: Bool { steps.contains(where: \.needsAdmin) }

    /// The kit's preflight for the planned steps (kit 0.14), when a plan was built.
    public var preflight: PreflightReport?

    /// Why this plan cannot run as it stands — the kit's reason, the same
    /// text an execution would be refused with — or `nil` when it can.
    /// Such a plan is shown with the blocked steps marked, and neither the
    /// sheet nor the queue starts it.
    public var blocker: String? { state == .planned ? preflight?.refusal : nil }

    /// `true` when the plan is blocked because macOS keeps the app out of
    /// another app's data — Full Disk Access lifts it.
    public var needsFullDiskAccess: Bool { blocker != nil && preflight?.needsFullDiskAccess == true }

    /// Creates an outcome.
    public init(state: State, steps: [Step], messages: [String], undo: String?) {
        self.state = state; self.steps = steps; self.messages = messages; self.undo = undo
    }

    /// Maps the privileged helper's answer into an outcome.
    /// - Parameter privileged: The helper's reply.
    /// - Returns: The outcome; helper errors (not authorized, unreachable) become `.failed`.
    public static func from(privileged: PrivilegedOutcome) -> ActionOutcome {
        let state: State
        switch privileged.state {
        case "done": state = .done
        case "refused" where privileged.detail == "not authorized":
            state = .refused(String(localized: "Anmeldung abgebrochen oder abgelehnt — nichts geändert"))
        case "refused": state = .refused(privileged.detail ?? "refused")
        default: state = .failed(privileged.detail ?? privileged.state)
        }
        let steps = privileged.steps.enumerated().map { index, pair in
            Step(id: index, command: pair.first ?? "", description: pair.dropFirst().first ?? "", needsAdmin: true)
        }
        var outcome = ActionOutcome(state: state, steps: steps, messages: privileged.messages, undo: privileged.undo)
        outcome.authorizationDenied = privileged.state == "refused" && privileged.detail == "not authorized"
        return outcome
    }

    /// Maps an engine status and plan into an outcome.
    /// - Parameters:
    ///   - status: The engine's status.
    ///   - plan: The engine's planned commands.
    ///   - messages: The engine's notes.
    ///   - undo: The engine's undo hint.
    ///   - preflight: The kit's findings for `plan`, step by step.
    static func from(status: RemediationStatus, plan: [PlannedCommand], messages: [String],
                     undo: String?, preflight: PreflightReport? = nil) -> ActionOutcome {
        let state: State
        switch status {
        case .planned: state = .planned
        case .appliedOk: state = .done
        case .appliedFailed(let detail): state = .failed(detail)
        case .refused(let reason): state = .refused(reason)
        }
        let steps = plan.enumerated().map { index, command in
            Step(id: index, command: command.display, description: command.description,
                 needsAdmin: command.command == "/usr/bin/sudo",
                 finding: preflight.flatMap { index < $0.findings.count ? $0.findings[index] : nil } ?? .ok)
        }
        // "refused: …" repeats the state's reason; the preflight lines are the
        // CLI's wording of what the steps carry as findings — keep the rest.
        let hidden = ["refused:", "preflight:", "blocked:", "Full Disk Access:"]
        var outcome = ActionOutcome(state: state, steps: steps,
                                    messages: messages.filter { line in !hidden.contains(where: line.hasPrefix) },
                                    undo: undo)
        outcome.preflight = preflight
        return outcome
    }
}

// MARK: - Performing

/// Runs commands but refuses `sudo`: the app cannot answer a password
/// prompt, and privileged steps are the helper's job (Phase 5). A second
/// line of defence behind the "no admin step in the plan" check.
public struct NoSudoRunner: CommandRunner {
    /// The runner that executes everything else.
    public let inner: CommandRunner

    /// Creates the guard.
    /// - Parameter inner: The real runner.
    public init(inner: CommandRunner = SystemCommandRunner()) { self.inner = inner }

    public func run(command: String, arguments: [String], timeout: TimeInterval) -> CommandResult {
        guard command != "/usr/bin/sudo" else {
            return CommandResult(exitCode: 126, stdout: "",
                                 stderr: "needs administrator rights — the app runs this with its helper (not yet)")
        }
        return inner.run(command: command, arguments: arguments, timeout: timeout)
    }

    public func runInteractive(command: String, arguments: [String], timeout: TimeInterval) -> Int32 {
        guard command != "/usr/bin/sudo" else { return 126 }
        return inner.runInteractive(command: command, arguments: arguments, timeout: timeout)
    }
}

/// Performs a request: plans it (dry-run) or executes it.
public protocol ActionPerforming: Sendable {
    /// Plans or executes a request. Called off the main thread; may take seconds (it rescans).
    /// - Parameters:
    ///   - request: What to do.
    ///   - apply: `false` plans only (dry-run), `true` executes.
    /// - Returns: The engine's answer.
    func perform(_ request: ActionRequest, apply: Bool) -> ActionOutcome
}

/// The real performer: the CLI's engines with a `NoSudoRunner`.
///
/// `@unchecked Sendable`: it holds a `CommandRunner` (not declared
/// `Sendable`), used by one action at a time — the sheet runs plan and
/// execute sequentially. The inventory's BTM cache is shared with the scan
/// task and locked (kit 0.12.2); actions only read a dump from it and give
/// the engines a cache of their own (`actionCache`).
public struct EnginePerformer: ActionPerforming, @unchecked Sendable {
    private let runner: CommandRunner
    private let btmCache: BTMDumpCache?
    private let presence: @Sendable () -> AppPresenceSources
    private let quietBTM: (@Sendable () -> QuietBTMRead)?
    /// Where the engines record what they really executed (kit 0.15);
    /// `nil` records nothing — the default, so no test writes a history.
    private let history: HistoryStore?

    /// Creates the performer.
    /// - Parameters:
    ///   - btmCache: The inventory's dump cache — the engines' resolution scan
    ///     reuses it instead of paying a cold dump per action.
    ///   - presence: Presence sources for app leftovers (AppKit lives in the app).
    ///   - quietBTM: Reads Background Task Management through the helper
    ///     (no Touch ID) — asked only when the cache holds no dump yet.
    ///   - runner: Executes commands; wrapped so `sudo` is always refused.
    ///   - history: The history the engines write executions to; the app
    ///     passes the user's (`HistoryStore(tool: "app")`).
    public init(btmCache: BTMDumpCache?, presence: @escaping @Sendable () -> AppPresenceSources,
                quietBTM: (@Sendable () -> QuietBTMRead)? = nil,
                runner: CommandRunner = SystemCommandRunner(), history: HistoryStore? = nil) {
        self.history = history
        self.runner = NoSudoRunner(inner: runner)
        self.btmCache = btmCache
        self.presence = presence
        self.quietBTM = quietBTM
    }

    /// The dump cache one remediation run hands to the engine — its own, so
    /// the engine's resolution scan finds a dump and nobody else's flag moves.
    ///
    /// Two things went wrong with the shared cache (app 1.2.2):
    /// - An action planned before the inventory had a dump met an empty
    ///   cache; the engine then ran `sfltool dumpbtm` itself and macOS asked
    ///   for administrator authentication — for a plan. With a usable helper
    ///   the dump now comes from there.
    /// - `preferCached` is one flag for everyone: a fresh inventory scan
    ///   (the watch, ⇧⌘R) clears it while it waits for the helper, and an
    ///   engine scan reading it in that window dumped — and prompted —
    ///   itself (review 2026-12-12). The action's copy has its own flag.
    ///
    /// Without a dump and without a usable helper the cache comes back empty
    /// and the engine reads BTM itself, as before; `keep` hands that dump on.
    private func actionCache() -> BTMDumpCache? {
        guard let btmCache else { return nil }
        let own = BTMDumpCache()
        if let kept = btmCache.snapshot {
            own.store(kept.text, at: kept.taken)
        } else if let quietBTM, case .dump(let text) = quietBTM() {
            own.store(text)
        }
        own.preferCached = true
        keep(own)
        return own
    }

    /// Gives the inventory a dump an action obtained — only while the
    /// inventory has none: a scan may have stored a newer one meanwhile, and
    /// that one must not be replaced by the action's older dump.
    private func keep(_ own: BTMDumpCache?) {
        guard let btmCache, btmCache.text == nil, let dump = own?.snapshot else { return }
        btmCache.store(dump.text, at: dump.taken)
    }

    public func perform(_ request: ActionRequest, apply: Bool) -> ActionOutcome {
        switch request {
        case .remediation(let name, let key):
            // "remove-working" is `remove` with the working lock lifted (kit 0.10).
            let working = name == Controllability.removeWorking
            guard let operation = working ? .remove : RemediationOperation(rawValue: name) else {
                return ActionOutcome(state: .refused("unknown operation \(name)"), steps: [], messages: [], undo: nil)
            }
            let cache = actionCache()
            let engine = RemediationEngine(environment: RemediationEnvironment(runner: runner, btmCache: cache), history: history)
            let result = engine.run(operation: operation, target: key, apply: apply, allowWorking: working)
            keep(cache)
            return .from(status: result.status, plan: result.plan, messages: result.messages, undo: result.undoHint,
                         preflight: result.preflight)
        case .leftovers(let id):
            let result = CleanupEngine(environment: CleanupEnvironment(runner: runner), history: history)
                .removeAppLeftovers(bundleIdentifier: id, sources: presence(), apply: apply)
            return .from(status: result.status, plan: result.plan, messages: result.messages, undo: result.undoHint,
                         preflight: result.preflight)
        case .restore(let name):
            let result = CleanupEngine(environment: CleanupEnvironment(runner: runner), history: history).restore(name: name, apply: apply)
            return .from(status: result.status, plan: result.plan, messages: result.messages, undo: result.undoHint,
                         preflight: result.preflight)
        case .purge(let name, _):
            // Both stores: the kit finds the entry, and plans `rm` as the user
            // only for an entry of the user's own quarantine that is theirs
            // through and through (kit 0.13); everything else is `sudo` → helper.
            let result = CleanupEngine(environment: CleanupEnvironment(runner: runner), history: history).purge(name: name, apply: apply)
            return .from(status: result.status, plan: result.plan, messages: result.messages, undo: result.undoHint,
                         preflight: result.preflight)
        case .manual:
            return ActionOutcome(state: .refused(String(localized: "von Hand — LaunchKeeper führt das nicht aus")),
                                 steps: [], messages: [], undo: nil)
        case .uninstall(let id):
            // Uninstalls always need root and run in the helper, which keeps its
            // entries in the root-owned tree — the plan names that place (kit 0.12).
            let result = CleanupEngine(environment: CleanupEnvironment(runner: runner,
                                                                       quarantineRoot: LaunchKeeperPaths.systemQuarantine),
                                       history: history)
                .uninstall(packageIdentifier: id, apply: apply)
            return .from(status: result.status, plan: result.plan, messages: result.messages, undo: result.undoHint,
                         preflight: result.preflight)
        }
    }
}

// MARK: - Batches (Phase 10)

/// Performs many requests in one go — the queue's engine.
public protocol BatchPerforming: Sendable {
    /// Plans or executes a list of requests.
    ///
    /// Called off the main thread; blocks until done.
    /// - Parameters:
    ///   - requests: What to do, in order.
    ///   - apply: `false` plans (dry-run), `true` executes.
    ///   - shouldContinue: Asked between entries; `false` stops the batch.
    ///   - progress: Called after each entry with its position and outcome (any thread).
    /// - Returns: One outcome per request, in order.
    func performBatch(_ requests: [ActionRequest], apply: Bool,
                      shouldContinue: @escaping @Sendable () -> Bool,
                      progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome]
}

extension EnginePerformer: BatchPerforming {
    /// The app-side batch: all remediation entries against ONE scan (kit
    /// 0.11 `runBatch`), then leftovers, restores and uninstalls one by one.
    /// `sudo` stays refused (`NoSudoRunner`) — admin plans go to the helper.
    public func performBatch(_ requests: [ActionRequest], apply: Bool,
                             shouldContinue: @escaping @Sendable () -> Bool,
                             progress: @escaping @Sendable (Int, ActionOutcome) -> Void) -> [ActionOutcome] {
        var outcomes = [ActionOutcome?](repeating: nil, count: requests.count)
        var remediation: [(index: Int, request: RemediationRequest)] = []
        var others: [Int] = []
        for (index, request) in requests.enumerated() {
            if case .remediation(let name, let key) = request {
                let working = name == Controllability.removeWorking
                guard let operation = working ? .remove : RemediationOperation(rawValue: name) else {
                    let outcome = ActionOutcome(state: .refused("unknown operation \(name)"), steps: [], messages: [], undo: nil)
                    outcomes[index] = outcome; progress(index, outcome); continue
                }
                remediation.append((index, RemediationRequest(operation: operation, target: key, allowWorking: working)))
            } else {
                others.append(index)
            }
        }
        if !remediation.isEmpty {
            let cache = actionCache()
            defer { keep(cache) }
            let engine = RemediationEngine(environment: RemediationEnvironment(runner: runner, btmCache: cache), history: history)
            _ = engine.runBatch(remediation.map(\.request), apply: apply, shouldContinue: shouldContinue,
                                progress: { position, result in
                let outcome = ActionOutcome.from(status: result.status, plan: result.plan,
                                                 messages: result.messages, undo: result.undoHint,
                                                 preflight: result.preflight)
                outcomes[remediation[position].index] = outcome
                progress(remediation[position].index, outcome)
            })
        }
        for index in others {
            let outcome = shouldContinue()
                ? perform(requests[index], apply: apply)
                : ActionOutcome(state: .refused(String(localized: "angehalten — nicht ausgeführt")), steps: [], messages: [], undo: nil)
            outcomes[index] = outcome
            progress(index, outcome)
        }
        return outcomes.map { $0 ?? ActionOutcome(state: .failed("not run"), steps: [], messages: [], undo: nil) }
    }
}

// MARK: - Sheet state

/// The state of one action sheet: plan → (execute) → result.
@MainActor
@Observable
public final class ActionModel {
    /// Where the sheet is.
    public enum Phase: Equatable {
        /// Computing the plan (a rescan runs).
        case planning
        /// The plan is ready; nothing has changed yet.
        case planned(ActionOutcome)
        /// Executing.
        case executing(ActionOutcome)
        /// Executed (or refused while executing) — the result.
        case finished(ActionOutcome)
    }

    /// What the sheet is about.
    public let request: ActionRequest
    /// The current phase.
    public private(set) var phase: Phase = .planning
    private let performer: ActionPerforming
    /// Executes plans with administrator steps through the privileged
    /// helper — `nil` while the helper is not set up (then such plans are shown only).
    public var privileged: ActionPerforming?

    /// Creates the model; call `plan()` to start.
    /// - Parameters:
    ///   - request: What to do.
    ///   - performer: Plans, and executes plans without admin steps (tests inject a stub).
    ///   - privileged: Executes plans with admin steps (the helper), if available.
    public init(request: ActionRequest, performer: ActionPerforming, privileged: ActionPerforming? = nil) {
        self.request = request
        self.performer = performer
        self.privileged = privileged
    }

    /// `true` when the plan needs administrator rights and will go through the helper (Touch ID).
    /// The planned outcome when preflight blocks it — the sheet then shows
    /// why and what to do instead of the execute button's usual footer.
    public var blockedPlan: ActionOutcome? {
        guard case .planned(let outcome) = phase, outcome.blocker != nil else { return nil }
        return outcome
    }

    public var executesPrivileged: Bool {
        guard case .planned(let outcome) = phase else { return false }
        return outcome.needsAdmin
    }

    /// Whether "Ausführen" is available: a plan exists, the gate allowed it,
    /// preflight found no step that cannot work (kit 0.14), and — for a plan
    /// with administrator steps — the helper is available and the request
    /// is one the helper runs.
    public var canExecute: Bool {
        guard case .planned(let outcome) = phase, outcome.state == .planned, !outcome.steps.isEmpty,
              outcome.blocker == nil else { return false }
        return !outcome.needsAdmin || (privileged != nil && request.privileged != nil)
    }

    /// Computes the plan (dry-run). Nothing changes on the Mac.
    public func plan() async {
        phase = .planning
        let performer = self.performer, request = self.request
        let outcome = await Task.detached(priority: .userInitiated) { performer.perform(request, apply: false) }.value
        phase = .planned(outcome)
    }

    /// Whether the last execution went through the privileged helper.
    public private(set) var lastRunPrivileged = false

    /// `true` when the helper failed before executing anything: it was not
    /// reachable, outdated, or refused the authorization. Such outcomes carry
    /// no executed steps, so nothing on the Mac changed and the fix is on the
    /// helper's side (restart or set up again), not on the entry's.
    public var helperFailedBeforeRunning: Bool {
        guard lastRunPrivileged, case .finished(let outcome) = phase,
              case .failed = outcome.state else { return false }
        return outcome.steps.isEmpty
    }

    /// Executes the planned action — only when `canExecute`.
    public func execute() async {
        guard canExecute, case .planned(let plan) = phase else { return }
        phase = .executing(plan)
        lastRunPrivileged = plan.needsAdmin
        // Administrator steps never run in the app process: they go to the helper.
        guard let performer = plan.needsAdmin ? privileged : self.performer else { return }
        let request = self.request
        let outcome = await Task.detached(priority: .userInitiated) { performer.perform(request, apply: true) }.value
        phase = .finished(outcome)
    }
}

// MARK: - Preflight in words

/// The kit's preflight findings (kit 0.14) in the app's language.
public enum PreflightText {
    /// What a finding means for its step, or `nil` for `.ok`.
    /// - Parameter finding: The kit's finding for one planned step.
    /// - Returns: One sentence for the plan row.
    public static func describe(_ finding: PreflightFinding) -> String? {
        switch finding {
        case .ok: return nil
        case .gone(let path): return String(localized: "Schon weg: \(path) — hier ist nichts mehr zu tun.")
        case .needsFullDiskAccess(let path):
            return String(localized: "Geht so nicht: macOS schützt \(path). Dafür braucht LaunchKeeper Festplattenvollzugriff.")
        case .needsRoot(let path):
            return String(localized: "Geht so nicht: \(path) lässt sich nur mit Administratorrechten ändern.")
        case .immutable(let path):
            return String(localized: "Geht so nicht: \(path) ist gesperrt (Schutzattribut) — erst entsperren.")
        case .serviceStillLoaded(let target):
            return String(localized: "Hinweis: \(target) ist noch geladen und läuft bis zur Abmeldung weiter — besser zuerst deaktivieren.")
        }
    }

    /// Full Disk Access of the app itself, in words for the Settings.
    /// - Parameter access: The kit's probe result.
    /// - Returns: The state as a short phrase.
    public static func describe(_ access: FullDiskAccess) -> String {
        switch access {
        case .granted: return String(localized: "erteilt")
        case .denied: return String(localized: "nicht erteilt")
        case .unknown: return String(localized: "nicht feststellbar")
        }
    }
}
