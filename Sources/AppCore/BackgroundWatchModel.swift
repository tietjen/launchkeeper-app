//
//  BackgroundWatchModel.swift
//  AppCore — the watch of the per-user service (v2 Phase 6): new autostart
//  entries are noticed while LaunchKeeper is closed.
//
//  The service has no interface. The app writes two switches into the
//  watch's directory (`settings.json`) and reads what the service says
//  about itself (`agent.json`); the service follows the file.
//

import Foundation
import Observation
import LaunchKeeperKit

/// The service's autostart watch as Settings and the watch view show it.
@MainActor
@Observable
public final class BackgroundWatchModel {
    /// What is shown.
    public enum Condition: Equatable, Sendable {
        /// The user has not turned it on.
        case off
        /// Turned on, but no service runs (the service itself is off, or it ended).
        case noService
        /// Turned on and the service runs, but it has not checked yet.
        case starting
        /// On; the last scan was not compared, with the reason.
        case skipped(String)
        /// On; the app's own watch runs and reports, the service only follows.
        case following
        /// On and checking.
        case watching
    }

    /// The user's switches.
    public private(set) var settings: AutostartWatchSettings
    /// What the service last wrote about its watch; `nil` when it wrote nothing.
    public private(set) var status: AutostartWatchStatus?
    /// Why a switch could not be written, for display.
    public private(set) var lastError: String?

    private let store: AutostartWatchStore
    private let isAlive: (AutostartWatchStatus) -> Bool

    /// Creates the model.
    /// - Parameters:
    ///   - store: The watch's files.
    ///   - isAlive: Whether the process that wrote a status still exists.
    public init(store: AutostartWatchStore = AutostartWatchStore(),
                isAlive: @escaping (AutostartWatchStatus) -> Bool = { $0.processExists }) {
        self.store = store
        self.isAlive = isAlive
        settings = store.settings()
        status = store.status()
    }

    /// Reads the files again.
    public func refresh() {
        settings = store.settings()
        status = store.status()
    }

    /// What to show.
    public var condition: Condition {
        guard settings.background else { return .off }
        // The process must exist — a status file outlives a crash.
        guard let status, isAlive(status) else { return .noService }
        guard status.enabled, status.lastCheck != nil || status.lastSkip != nil else { return .starting }
        if let skip = status.lastSkip { return .skipped(skip) }
        return status.deferring ? .following : .watching
    }

    /// Turns the service's watch on or off.
    /// - Parameter on: The wanted state.
    public func setBackground(_ on: Bool) {
        var changed = store.settings()
        changed.background = on
        write(changed)
        // Off: the service forgets its reference when it reads the switch.
        // Should no service run to read it, the reference goes here — what
        // changes while the watch is off is not news later.
        if !on { store.removeBaseline() }
    }

    /// Carries the app's "Mitteilung" switch over to the service.
    /// - Parameter notify: Whether the service may show notifications.
    public func setNotify(_ notify: Bool) {
        // A file that cannot be read right now is left alone: the
        // defaults would be written back and turn the watch off.
        guard var changed = store.readableSettings(), changed.notify != notify else { return }
        changed.notify = notify
        write(changed)
    }

    /// Call when the service itself was turned off: nobody watches then,
    /// and the next start must not report what happened in between.
    public func serviceTurnedOff() {
        store.removeBaseline()
        refresh()
    }

    private func write(_ changed: AutostartWatchSettings) {
        lastError = store.save(changed)
        refresh()
    }
}
