//
//  main.swift
//  LaunchKeeperAgent — the per-user service that works while LaunchKeeper
//  is closed: it keeps the app ledger up to date (ledger project, Phase 2)
//  and, when the user turned that on, watches for new autostart entries
//  (v2 Phase 6).
//
//  Registered by the app via SMAppService.agent, started by launchd at
//  login. It runs as the user, never as root, and it has no interface: no
//  XPC, no socket, no arguments. It reads the application and library
//  folders and the autostart locations with the kit's rules and writes only
//  ~/Library/Application Support/launchkeeper/{ledger,watch} and the shared
//  watch log. The one thing it takes from outside is the watch's settings
//  file (two switches) the app writes; everything else the app learns from
//  the files the service writes.
//

import Foundation
import os
@preconcurrency import UserNotifications
import AppCore
import HelperShared
import LaunchKeeperKit

private let logger = Logger(subsystem: AgentIdentity.agentID, category: "ledger")

// The ledger is per user. Started as root (someone ran the binary with
// sudo) the agent would write nothing anyway — say so and leave.
guard geteuid() != 0 else {
    logger.error("refusing to run as root — the ledger is kept per user")
    exit(EXIT_FAILURE)
}

private let agent = LedgerAgent(version: AgentIdentity.version, log: { line in
    // Numbers and, after a failure, a path in the user's own library —
    // nothing that must stay out of this Mac's own log.
    logger.notice("\(line, privacy: .public)")
})

/// Shows the watch's findings as notifications of LaunchKeeper.
///
/// The binary lies in the app's `Contents/MacOS`, so its main bundle is the
/// app: the notifications appear under the app's name with the permission
/// the user gave the app, and a click opens the app at the entry (the app's
/// delegate reads the same `key`). The service never asks for permission
/// itself — a prompt from a process without a window would come out of
/// nowhere; the app asks when its own watch is turned on.
private enum AgentNotifier {
    /// At most this many single notifications per check; more become one.
    static let single = 3

    /// The notification center works only for a process whose main bundle
    /// is the app. Anywhere else (run from a build folder) asking for it
    /// raises an exception — so it is not asked.
    static var available: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier == HelperIdentity.appBundleID
    }

    /// Hands the events to macOS.
    /// - Parameters:
    ///   - events: New or changed entries of one check.
    ///   - done: Receives what became of them, as the status file keeps it:
    ///     `no-bundle`, `not-allowed`, `refused: …` or `handed-over`.
    static func deliver(_ events: [WatchEvent], done: @escaping @Sendable (String) -> Void) {
        guard available else { return done("no-bundle") }
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard [.authorized, .provisional].contains(settings.authorizationStatus) else { return done("not-allowed") }
            var requests: [UNNotificationRequest] = []
            if events.count > single {
                // After a login with much to report: one line, not a salvo.
                let content = UNMutableNotificationContent()
                content.title = WatchRecord.summaryHeadline(count: events.count)
                content.body = events.prefix(single).compactMap { $0.displayName ?? $0.key }.joined(separator: ", ") + " …"
                content.sound = .default
                requests.append(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
            } else {
                for event in events {
                    let record = WatchRecord(event: event, date: Date(), isOwn: false)
                    let content = UNMutableNotificationContent()
                    content.title = record.headline
                    content.body = record.detail
                    content.sound = .default
                    if let key = event.key { content.userInfo = ["key": key] }
                    requests.append(UNNotificationRequest(identifier: record.id.uuidString, content: content, trigger: nil))
                }
            }
            let group = DispatchGroup()
            let failure = FailureBox()
            for request in requests {
                group.enter()
                UNUserNotificationCenter.current().add(request) { error in
                    if let error { failure.set(error.localizedDescription) }
                    group.leave()
                }
            }
            group.notify(queue: .global(qos: .utility)) {
                done(failure.text.map { "refused: \($0)" } ?? "handed-over")
            }
        }
    }

    /// The first error of several hand-overs.
    private final class FailureBox: @unchecked Sendable {
        private let lock = NSLock()
        private var stored: String?
        var text: String? { lock.withLock { stored } }
        func set(_ value: String) { lock.withLock { if stored == nil { stored = value } } }
    }
}

private let watchLogger = Logger(subsystem: AgentIdentity.agentID, category: "watch")
private let watcher = AutostartAgent(version: AgentIdentity.version,
                                     deliver: { events, done in AgentNotifier.deliver(events, done: done) },
                                     log: { line in
    // Counts, and a path on an autostart location — nothing that must
    // stay out of this Mac's own log.
    watchLogger.notice("\(line, privacy: .public)")
})

// A clean exit on SIGTERM (logout, unregistering): launchd restarts the
// agent only after a failure, so "stopped" stays stopped. The status file
// goes first — a reader sees at once that nobody keeps the ledger.
signal(SIGTERM, SIG_IGN)
private let terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminate.setEventHandler {
    logger.notice("stopping")
    agent.retireStatus()
    watcher.retireStatus()
    exit(EXIT_SUCCESS)
}
terminate.resume()

/// What identifies the file at a path: its inode and when it was written.
private func fingerprint(_ path: String) -> String? {
    var info = stat()
    guard lstat(path, &info) == 0 else { return nil }
    return "\(info.st_ino)-\(info.st_mtimespec.tv_sec)"
}

// An app update replaces the bundle, and with it this binary — but the
// process would run the old code until the next login. So it looks at its
// own file now and then and, once that is another one, leaves with a
// failure: launchd (KeepAlive, SuccessfulExit false) starts the new
// binary. A file that is missing (the update is at work, or the app was
// deleted) decides nothing; macOS removes the service with the app.
private let executable = Bundle.main.executablePath
private let launched = executable.flatMap(fingerprint)
private let replaced = DispatchSource.makeTimerSource(queue: .main)
replaced.schedule(deadline: .now() + 300, repeating: 300, leeway: .seconds(60))
replaced.setEventHandler {
    guard let executable, let launched, let current = fingerprint(executable), current != launched else { return }
    logger.notice("the binary was replaced — leaving, so launchd starts the new one")
    agent.retireStatus()
    watcher.retireStatus()
    exit(EXIT_FAILURE)
}
replaced.resume()

logger.notice("LaunchKeeperAgent \(AgentIdentity.version, privacy: .public) started")
agent.start()
// Off until the user turns it on in the app; then it follows that switch.
watcher.start()
dispatchMain()
