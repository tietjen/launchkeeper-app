//
//  LedgerServiceModel.swift
//  AppCore — the per-user ledger service (ledger project, Phase 2): is it
//  registered, is it alive, when did it last look.
//
//  The service has no interface. The app turns it on and off through
//  macOS (`SMAppService`, behind `LedgerServiceControlling`) and learns
//  everything else from the files the service writes into the ledger's
//  directory.
//

import Foundation
import Observation
import HelperShared
import LaunchKeeperKit

/// How macOS knows the ledger service.
public enum LedgerServiceRegistration: Equatable, Sendable {
    /// Not registered: it does not start at login.
    case off
    /// Registered and allowed.
    case on
    /// Registered, but the user switched it off under Login Items.
    case needsApproval
    /// The app does not run from its bundle, so there is no service to register.
    case unavailable
}

/// Registers the service with macOS — `SMAppService` in the app, a fake in tests.
@MainActor
public protocol LedgerServiceControlling: AnyObject {
    /// What macOS says right now.
    var registration: LedgerServiceRegistration { get }
    /// Registers the service; it starts at once and at every login.
    func register() throws
    /// Unregisters the service; macOS stops it.
    func unregister() async throws
}

/// The ledger service as Settings, the overview and the Apps view show it.
@MainActor
@Observable
public final class LedgerServiceModel {
    /// What is shown.
    public enum Condition: Equatable, Sendable {
        /// Off — the ledger moves on only when the app or the CLI updates it.
        case off
        /// The user must allow it under Login Items.
        case needsApproval
        /// The app does not run from its bundle.
        case unavailable
        /// On, but no process of the service is there (just turned on, or it ended).
        case silent
        /// On, alive, but still the binary of an older app version.
        case outdated(running: String)
        /// On and alive.
        case running
    }

    /// macOS's word.
    public private(set) var registration: LedgerServiceRegistration = .off
    /// What the service last wrote about itself; `nil` when none runs.
    public private(set) var status: LedgerAgentStatus?
    /// What the ledger knows about itself; `nil` before the first run.
    public private(set) var ledger: LedgerState?
    /// The last error of turning it on or off, for display.
    public private(set) var lastError: String?
    /// `true` when a restart took the service down and could not bring it
    /// up again. It stays off then — and that must not look like "the
    /// user turned it off".
    public private(set) var restartFailed = false

    private let control: LedgerServiceControlling?
    private let store: LedgerStore
    private let isAlive: (LedgerAgentStatus) -> Bool
    private let pause: (TimeInterval) async -> Void
    private var restarting = false

    /// How often `restart()` tries to register again, and how long it
    /// waits in between: right after unregistering, macOS may still be busy.
    public static let registerAttempts = 3
    /// How long `restart()` waits for the new process to say it runs.
    public static let startupWait: TimeInterval = 10

    /// Creates the model.
    /// - Parameters:
    ///   - control: Registers the service; `nil` when there is none (tests, a debug build).
    ///   - store: The ledger's files.
    ///   - isAlive: Whether the process that wrote a status still exists.
    ///   - pause: Waits that many seconds (tests: at once).
    public init(control: LedgerServiceControlling?, store: LedgerStore = LedgerStore(),
                isAlive: @escaping (LedgerAgentStatus) -> Bool = LedgerServiceModel.processExists,
                pause: @escaping (TimeInterval) async -> Void = { try? await Task.sleep(for: .seconds($0)) }) {
        self.control = control
        self.store = store
        self.isAlive = isAlive
        self.pause = pause
        refresh()
    }

    /// Whether the process that wrote a status still exists (the kit's
    /// check: same id, started no later than the status says).
    /// - Parameter status: The status.
    public nonisolated static func processExists(_ status: LedgerAgentStatus) -> Bool { status.processExists }

    /// Reads macOS's word and the service's files again.
    public func refresh() {
        registration = control?.registration ?? .unavailable
        // Only the service's own status — `launchkeeper ledger watch` in a
        // terminal writes another file and is none of the app's business.
        status = store.agentStatus(of: .service)
        ledger = store.state()
        if registration == .on { restartFailed = false }
    }

    /// What to show.
    public var condition: Condition {
        switch registration {
        case .off: return .off
        case .needsApproval: return .needsApproval
        case .unavailable: return .unavailable
        case .on:
            // The process must exist. The age of its last sign of life
            // says nothing either way: timers stand still while the Mac
            // sleeps, and a status file outlives a crash.
            guard let status, isAlive(status) else { return .silent }
            return status.version == AgentIdentity.version ? .running : .outdated(running: status.version)
        }
    }

    /// `true` when the service is registered, whatever its state.
    public var isOn: Bool { registration == .on || registration == .needsApproval }

    /// Turns the service on or off.
    /// - Parameter on: The wanted state.
    public func set(_ on: Bool) async {
        guard let control, !restarting else { return }
        do {
            if on { try control.register() } else { try await control.unregister() }
            lastError = nil
            restartFailed = false
        } catch {
            lastError = error.localizedDescription
            refresh()
            return
        }
        refresh()
        // Just turned on: give the process a moment to say it is there,
        // instead of showing "no service runs" until someone looks again.
        if on && registration == .on { await awaitProcess(otherThan: nil) }
    }

    /// Waits, for `startupWait` at most, until a process of the service
    /// says it runs.
    /// - Parameter previous: The status of the process that was stopped;
    ///   its file may still lie there while it winds down and must not be
    ///   taken for the new one's.
    private func awaitProcess(otherThan previous: LedgerAgentStatus?) async {
        var waited: TimeInterval = 0
        while waited < Self.startupWait {
            if let status, status.pid != previous?.pid || status.started != previous?.started,
               condition != .silent { return }
            await pause(1)
            waited += 1
            refresh()
        }
    }

    /// Stops and starts the service, so the binary of this app version
    /// runs. (The agent also leaves by itself when its binary was
    /// replaced; this is the immediate way.) One restart at a time — two
    /// windows must not interleave their steps.
    public func restart() async {
        guard let control, registration == .on, !restarting else { return }
        restarting = true
        defer { restarting = false }
        let previous = status
        do {
            try await control.unregister()
        } catch {
            lastError = error.localizedDescription
            refresh()
            return
        }
        // From here on the service is down: bringing it up again must not
        // fail on the first refusal.
        var failure: Error?
        for attempt in 1...Self.registerAttempts {
            do {
                try control.register()
                failure = nil
                break
            } catch {
                failure = error
                if attempt < Self.registerAttempts { await pause(1) }
            }
        }
        if let failure {
            lastError = failure.localizedDescription
            refresh()
            restartFailed = registration != .on
            return
        }
        lastError = nil
        // Wait for the NEW process to say it runs — otherwise the view
        // would go on showing what the old one left.
        refresh()
        await awaitProcess(otherThan: previous)
    }

    /// Restarts the service when it still runs an older version. Called
    /// once at launch; does nothing in every other state.
    public func restartIfOutdated() async {
        if case .outdated = condition { await restart() }
    }
}
