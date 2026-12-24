//
//  UpdateInstallModel.swift
//  AppCore — replacing an app with its newer version (update project,
//  Phase 3; kit 0.21): verify, replace, and the way back.
//
//  The work is the kit's `AppUpdateInstaller` — the same code as
//  `launchkeeper update`. This model only decides WHEN it runs and keeps
//  what it said:
//  - nothing runs by itself; every run is one the user asked for,
//  - one run at a time (a download and a swap are not interleaved),
//  - the kit's call blocks for as long as a download takes, so it runs on
//    a queue of its own, never on the main actor,
//  - a result counts only for the app it was worked out for.
//

import Foundation
import Observation
import LaunchKeeperKit

/// State of "verify / update / bring back" for the installed apps.
@MainActor
@Observable
public final class UpdateInstallModel {
    /// What the model runs — replaced in tests.
    public struct Sources: Sendable {
        /// Plans, verifies or replaces one app. Blocks; called off the main actor.
        public var install: @Sendable (AppIdentity, UpdateInstallMode) -> UpdateInstallResult
        /// Brings the version an update replaced back (`apply == false`: only the plan). Blocks.
        public var undo: @Sendable (_ entry: String, _ apply: Bool) -> UpdateInstallResult

        /// Creates the sources.
        public init(install: @escaping @Sendable (AppIdentity, UpdateInstallMode) -> UpdateInstallResult,
                    undo: @escaping @Sendable (String, Bool) -> UpdateInstallResult) {
            self.install = install
            self.undo = undo
        }

        /// The real Mac. The app is read again right before the run — its
        /// identifier, its version and its update facts: what the list
        /// showed may be minutes old, and the app may have updated itself
        /// meanwhile. Another app at that place is refused before anything
        /// is downloaded.
        public static let live = Sources(
            install: { app, mode in
                let info = NSDictionary(contentsOfFile: app.path + "/Contents/Info.plist") as? [String: Any]
                guard let fresh = UpdateInstallModel.fresh(app, info: info),
                      let facts = UpdateChecker.facts(for: [fresh]).first else {
                    var result = UpdateInstallResult(app: app, source: .unknown)
                    result.reason = "the app at this place changed or cannot be read — read the apps again"
                    return result
                }
                return AppUpdateInstaller.live(client: client, tool: "app").install(facts, mode: mode)
            },
            undo: { AppUpdateInstaller.live(client: client, tool: "app").undo(name: $0, apply: $1) })

        /// How the app names itself to a server, like the command line does.
        private static let client = "launchkeeper/" + QuarantineStore.toolVersion
    }

    /// The app and the checked status the update sheet works on.
    public struct Target: Identifiable, Sendable {
        /// The installed app.
        public let app: AppIdentity
        /// What the last check said about it.
        public let status: AppUpdateStatus
        /// The app's bundle path.
        public var id: String { app.path }

        /// Creates a target.
        public init(app: AppIdentity, status: AppUpdateStatus) {
            self.app = app
            self.status = status
        }
    }

    /// The run under way.
    public struct Job: Equatable, Sendable {
        /// What a run does.
        public enum Kind: Equatable, Sendable {
            /// Downloads and checks, then discards.
            case verify
            /// Replaces the app.
            case apply
            /// Plans bringing the old version back.
            case undoPlan
            /// Brings the old version back.
            case undo
        }

        /// The app's bundle path, or the quarantine entry's name for an undo.
        public var subject: String
        /// What the run does.
        public var kind: Kind
    }

    /// The app whose update sheet is open. Kept here, not in a row of the
    /// detail: the rows — and with a filter the whole detail — change when
    /// the app has been replaced, and the sheet must outlive that.
    public var target: Target?
    /// The run under way; `nil` when none runs.
    public private(set) var job: Job?
    /// The last result per app, by bundle path. Read through `result(for:)`.
    public private(set) var results: [String: UpdateInstallResult] = [:]
    /// The last undo result per quarantine entry.
    public private(set) var undone: [String: UpdateInstallResult] = [:]

    private let sources: Sources

    /// Creates the model.
    /// - Parameter sources: What it runs; default: the real thing.
    public init(sources: Sources = .live) {
        self.sources = sources
    }

    /// `true` while any run is under way — no second one starts.
    public var isBusy: Bool { job != nil }

    /// Whether LaunchKeeper itself can install the update a check found.
    /// Sparkle: only when the pre-check holds (HTTPS, a key in the
    /// installed app, a signed entry). Homebrew: when the cask is known.
    /// The App Store installs its own updates.
    /// - Parameter status: What the last check said about the app.
    public static func canInstall(_ status: AppUpdateStatus) -> Bool {
        // LaunchKeeper updates itself through its own updater; the kit
        // refuses it as well.
        guard status.state == .available,
              status.facts.app.bundleIdentifier.lowercased() != ownIdentifier else { return false }
        switch status.source {
        case .sparkle: return status.verification == .passed
        case .homebrew: return status.facts.cask != nil
        case .appStore, .unknown: return false
        }
    }

    /// LaunchKeeper's own bundle identifier, lower-cased.
    static let ownIdentifier = "de.paranoidsecurity.launchkeeper"

    /// The app as it is on disk right now: the identifier must still be
    /// the listed one, the version is taken from the bundle. `nil` when
    /// another app lies there or the bundle cannot be read.
    /// - Parameters:
    ///   - app: The app as the list showed it.
    ///   - info: The bundle's `Info.plist`, read just now.
    nonisolated public static func fresh(_ app: AppIdentity, info: [String: Any]?) -> AppIdentity? {
        guard let info, let identifier = info["CFBundleIdentifier"] as? String,
              identifier == app.bundleIdentifier else { return nil }
        var fresh = app
        fresh.version = info["CFBundleShortVersionString"] as? String
        return fresh
    }

    /// Verifies or replaces one app. Ignored while another run is under way.
    /// - Parameters:
    ///   - app: The installed app.
    ///   - mode: `.verify` or `.apply` (`.plan` is what the check already showed).
    /// - Returns: What the kit said; `nil` when the call was ignored.
    @discardableResult
    public func run(_ app: AppIdentity, mode: UpdateInstallMode) async -> UpdateInstallResult? {
        guard job == nil else { return nil }
        job = Job(subject: app.path, kind: mode == .apply ? .apply : .verify)
        defer { job = nil }
        let install = sources.install
        let result = await Self.offMain { install(app, mode) }
        results[app.path] = result
        return result
    }

    /// Plans or performs bringing back the version an update replaced.
    /// Ignored while another run is under way.
    /// - Parameters:
    ///   - entry: The quarantine entry's name.
    ///   - apply: `false` shows what would happen and changes nothing.
    /// - Returns: What the kit said; `nil` when the call was ignored.
    @discardableResult
    public func undo(entry: String, apply: Bool) async -> UpdateInstallResult? {
        guard job == nil else { return nil }
        job = Job(subject: entry, kind: apply ? .undo : .undoPlan)
        defer { job = nil }
        let undo = sources.undo
        let result = await Self.offMain { undo(entry, apply) }
        undone[entry] = result
        // The app at that place is another version now: an older result
        // for it says nothing any more.
        if apply, result.outcome == .restored { results[result.app.path] = nil }
        return result
    }

    /// The last result for an app — `nil` when it was worked out for
    /// another app at that path. A result that changed the app (installed)
    /// is kept: it names the way back.
    /// - Parameter app: The installed app.
    public func result(for app: AppIdentity?) -> UpdateInstallResult? {
        guard let app, let result = results[app.path],
              result.app.bundleIdentifier == app.bundleIdentifier else { return nil }
        return result
    }

    /// Forgets the result of an app — the sheet that showed it was closed.
    /// - Parameter path: The app's bundle path.
    public func forget(path: String) {
        results[path] = nil
    }

    /// Forgets the undo result of a quarantine entry.
    /// - Parameter entry: The entry's name.
    public func forget(entry: String) {
        undone[entry] = nil
    }

    /// Runs blocking work on a queue of its own: a download can take
    /// minutes, and a thread of the cooperative pool must not wait that long.
    private static func offMain<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
        await withCheckedContinuation { (done: CheckedContinuation<T, Never>) in
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: work()) }
        }
    }
}
