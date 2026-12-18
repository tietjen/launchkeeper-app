//
//  main.swift
//  LaunchKeeperAgent — the per-user service that keeps the app ledger up
//  to date while LaunchKeeper is closed (ledger project, Phase 2).
//
//  Registered by the app via SMAppService.agent, started by launchd at
//  login. It runs as the user, never as root, and it has no interface: no
//  XPC, no socket, no arguments, no configuration file. It reads the
//  application and library folders with the kit's rules and writes only
//  ~/Library/Application Support/launchkeeper/ledger. The app talks to it
//  through those files alone.
//

import Foundation
import os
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

// A clean exit on SIGTERM (logout, unregistering): launchd restarts the
// agent only after a failure, so "stopped" stays stopped. The status file
// goes first — a reader sees at once that nobody keeps the ledger.
signal(SIGTERM, SIG_IGN)
private let terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
terminate.setEventHandler {
    logger.notice("stopping")
    agent.retireStatus()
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
    exit(EXIT_FAILURE)
}
replaced.resume()

logger.notice("LaunchKeeperAgent \(AgentIdentity.version, privacy: .public) started")
agent.start()
dispatchMain()
