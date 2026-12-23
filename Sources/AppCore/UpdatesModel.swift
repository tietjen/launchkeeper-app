//
//  UpdatesModel.swift
//  AppCore — which installed apps have a newer version (update project,
//  Phase 2; kit 0.20): display only.
//
//  Two steps, kept apart on purpose:
//  - `prepare` reads local facts only — where an app's updates come from
//    and which server a check WOULD ask. No network.
//  - `check` asks those servers. It tells every vendor that its app is
//    installed here, so it runs only when the user asks for it — never by
//    itself, not at launch, not on a timer.
//
//  Nothing is downloaded and nothing is changed; the kit's `UpdateChecker`
//  is the same code as `launchkeeper updates`.
//

import Foundation
import Observation
import LaunchKeeperKit

/// What a check would reveal, and to whom — shown before the first check.
public struct UpdatePlan: Equatable, Sendable {
    /// Apps with a known update source: these are asked about.
    public var asked: Int
    /// Apps nothing is known about: not asked, not listed anywhere.
    public var withoutSource: Int
    /// The servers a check asks, by name.
    public var hosts: [String]

    /// Creates a plan.
    public init(asked: Int = 0, withoutSource: Int = 0, hosts: [String] = []) {
        self.asked = asked
        self.withoutSource = withoutSource
        self.hosts = hosts
    }
}

/// State of the update check in the "Apps" view.
@MainActor
@Observable
public final class UpdatesModel {
    /// What the model reads and asks — replaced in tests.
    public struct Sources: Sendable {
        /// The apps' local facts and whom a check would ask. No network.
        public var plan: @Sendable ([AppIdentity]) -> [AppUpdateStatus]
        /// Asks the sources. Blocks; called off the main actor.
        public var check: @Sendable ([AppUpdateFacts]) -> [AppUpdateStatus]
        /// The time, for "checked at".
        public var now: @Sendable () -> Date

        /// Creates the sources.
        public init(plan: @escaping @Sendable ([AppIdentity]) -> [AppUpdateStatus],
                    check: @escaping @Sendable ([AppUpdateFacts]) -> [AppUpdateStatus],
                    now: @escaping @Sendable () -> Date = { Date() }) {
            self.plan = plan
            self.check = check
            self.now = now
        }

        /// The real Mac and the real servers.
        public static let live = Sources(
            plan: { UpdateChecker().plan(UpdateChecker.facts(for: $0)) },
            check: { UpdateChecker().check($0) })
    }

    /// What is known per app, by bundle path. Read through `status(for:)`:
    /// an entry counts only for the app it was worked out for.
    public private(set) var statuses: [String: AppUpdateStatus] = [:]
    /// `true` once the local facts have been read.
    public private(set) var prepared = false
    /// `true` while local facts are read: what a check would ask is about to change.
    public var isPreparing: Bool { running > 0 }
    /// `true` while the sources are asked.
    public private(set) var isChecking = false
    /// When the last check finished; `nil` before the first one.
    public private(set) var checkedAt: Date?
    /// Shows only apps with a newer version.
    public var onlyAvailable = false

    private let sources: Sources
    /// Counts `prepare` runs: only the newest one's result is kept.
    private var preparing = 0
    /// `prepare` runs under way.
    private var running = 0

    /// Creates the model.
    /// - Parameter sources: What it reads and asks; default: the real thing.
    public init(sources: Sources = .live) {
        self.sources = sources
    }

    /// Reads the local facts of the apps. An answer the sources already
    /// gave is kept only where every local fact is still the same — path,
    /// identifier, version, build, feed, cask version: an update leaves
    /// the shown version alone often enough (a new build, a new cask
    /// revision). Everything else starts as "not asked".
    /// - Parameter apps: The installed apps.
    public func prepare(_ apps: [AppIdentity]) async {
        preparing += 1
        running += 1
        defer { running -= 1 }
        let run = preparing
        let plan = sources.plan
        let planned = await Task.detached(priority: .userInitiated) { plan(apps) }.value
        guard run == preparing else { return }
        var next: [String: AppUpdateStatus] = [:]
        for status in planned {
            let path = status.facts.app.path
            if let known = statuses[path], Self.answered(known), known.facts == status.facts {
                next[path] = known
            } else {
                next[path] = status
            }
        }
        statuses = next
        prepared = true
        dropEmptyFilter()
    }

    /// Asks the sources about exactly the apps that were prepared — what
    /// the user was shown is what is asked. A call while one runs is
    /// ignored. An answer is taken only for an app whose local facts are
    /// still the ones that were asked about: the app list may have been
    /// read again meanwhile.
    public func check() async {
        guard !isChecking, prepared else { return }
        isChecking = true
        defer { isChecking = false }
        let facts = statuses.values.map(\.facts).sorted { $0.app.path < $1.app.path }
        let check = sources.check
        // Blocks for as long as the slowest server takes: on a queue of
        // its own, not on a thread of the cooperative pool.
        let results = await withCheckedContinuation { (done: CheckedContinuation<[AppUpdateStatus], Never>) in
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: check(facts)) }
        }
        for result in results where statuses[result.facts.app.path]?.facts == result.facts {
            statuses[result.facts.app.path] = result
        }
        checkedAt = sources.now()
        dropEmptyFilter()
    }

    /// What is known about an app — `nil` when the entry at its path was
    /// worked out for another app or another version (the app was
    /// replaced or updated since).
    /// - Parameter app: The installed app.
    public func status(for app: AppIdentity?) -> AppUpdateStatus? {
        guard let app, let status = statuses[app.path], Self.same(status.facts.app, app) else { return nil }
        return status
    }

    /// Whether the sources offer a newer version of the app.
    public func hasUpdate(_ app: AppIdentity?) -> Bool {
        status(for: app)?.state == .available
    }

    /// What a check would ask, and whom.
    public var plan: UpdatePlan {
        let all = statuses.values
        let asked = all.filter { $0.source != .unknown }
        return UpdatePlan(asked: asked.count, withoutSource: all.count - asked.count,
                          hosts: Set(asked.compactMap(\.asks)).sorted())
    }

    /// Apps with a newer version on offer.
    public var availableCount: Int { statuses.values.filter { $0.state == .available }.count }

    /// Apps whose source gave no usable answer.
    public var unansweredCount: Int { statuses.values.filter { $0.state == .unknown }.count }

    /// Apps with a source that has not been asked since they last changed.
    public var notCheckedCount: Int { statuses.values.filter { $0.state == .notChecked }.count }

    /// Apps whose installed version is the current one.
    public var currentCount: Int { statuses.values.filter { $0.state == .current }.count }

    /// A filter that would hide every app is taken off — its switch is
    /// only offered while there is something to show.
    private func dropEmptyFilter() {
        if availableCount == 0 { onlyAvailable = false }
    }

    /// Whether a source has answered for this status.
    private static func answered(_ status: AppUpdateStatus) -> Bool {
        status.state == .available || status.state == .current || status.state == .unknown
    }

    /// Whether two identities are the same installed app in the same version.
    private static func same(_ lhs: AppIdentity, _ rhs: AppIdentity) -> Bool {
        lhs.path == rhs.path && lhs.bundleIdentifier == rhs.bundleIdentifier && lhs.version == rhs.version
    }
}

/// Addresses from a foreign source that the app may open.
public enum UpdateLinks {
    /// A release-notes address: HTTPS, a plain public host name, no
    /// credentials, bounded. `URL.host` decodes percent escapes — a feed
    /// could otherwise dress the shown host up as another one.
    /// - Parameter text: The address as the source wrote it.
    public static func web(_ text: String) -> URL? {
        guard text.utf8.count <= 2048, let url = URL(string: text), url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(), url.user == nil, url.password == nil,
              host.unicodeScalars.allSatisfy({ ("a"..."z").contains($0) || ("0"..."9").contains($0) || $0 == "." || $0 == "-" }),
              UpdateFetcher.isPublic(host: host) else { return nil }
        return url
    }

    /// The store page the kit names: exactly the App Store's own scheme,
    /// host and a numeric id.
    /// - Parameter text: The address as the kit built it.
    public static func store(_ text: String) -> URL? {
        let prefix = "macappstore://apps.apple.com/app/id"
        guard text.hasPrefix(prefix) else { return nil }
        let number = text.dropFirst(prefix.count)
        guard (1...20).contains(number.count), number.unicodeScalars.allSatisfy({ ("0"..."9").contains($0) }) else { return nil }
        return URL(string: text)
    }
}
