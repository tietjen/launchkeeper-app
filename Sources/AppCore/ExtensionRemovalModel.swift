//
//  ExtensionRemovalModel.swift
//  AppCore — removing a system extension (a driver, a network or security
//  extension) together with its app.
//
//  macOS keeps this to itself: `systemextensionsctl uninstall` refuses while
//  System Integrity Protection is on, and the installed copy under
//  /Library/SystemExtensions is protected. What macOS does offer: when the
//  FINDER moves the app that carries the extension to the Trash, macOS asks
//  for an administrator password and removes the extension with it. That
//  also holds when the Finder is asked by another program (tried on a real
//  driver, macOS 27.3, 2026-12-24).
//
//  So this model does exactly one thing: it asks the Finder to move the
//  app to the Trash, then reads `systemextensionsctl list` again and says
//  what really happened. Rules:
//  - only on a click, one removal at a time,
//  - the app is read again right before: it must still carry exactly this
//    extension, and it is never LaunchKeeper itself,
//  - the path goes to the script as an argument, never into its text,
//  - nothing is deleted: the app lies in the Trash and can be put back.
//

import Foundation
import Observation
import LaunchKeeperKit

/// State of "remove the extension together with its app".
@MainActor
@Observable
public final class ExtensionRemovalModel {
    /// What the Finder said to the request.
    public enum TrashResult: Equatable, Sendable {
        /// The app was moved to the Trash.
        case moved
        /// macOS did not let LaunchKeeper control the Finder (Automation).
        case notAllowed
        /// The user cancelled a dialog.
        case cancelled
        /// No answer in time — macOS may still be asking; the Finder goes on by itself.
        case noAnswer
        /// Anything else, with the Finder's message.
        case failed(String)
    }

    /// What macOS lists for an extension.
    public enum ExtensionState: Equatable, Sendable {
        /// Not listed any more.
        case gone
        /// Listed and waiting for the next restart to be removed.
        case leavingAtRestart
        /// Listed and on its way out ("terminating for uninstall") — look again.
        case leaving
        /// Listed and not marked for removal.
        case present
        /// The list could not be read.
        case unknown
    }

    /// How a removal ended.
    public enum Outcome: Equatable, Sendable {
        /// The extension is gone; the app lies in the Trash.
        case removed
        /// macOS removes the extension at the next restart; the app lies in the Trash.
        case afterRestart
        /// The app lies in the Trash, but macOS still lists the extension as before.
        case extensionStays
        /// The app lies in the Trash; the extension list could not be read.
        case unchecked
        /// Nothing changed: a dialog was cancelled.
        case cancelled
        /// The Finder did not answer in time; macOS may still be asking, and
        /// the app may still go to the Trash once the dialog is answered.
        case open
        /// Nothing changed: macOS does not let LaunchKeeper control the Finder.
        case notAllowed
        /// Nothing was tried, and why (English, from the checks).
        case refused(String)
        /// The Finder reported an error; the app is still in place.
        case failed(String)
    }

    /// What the model runs — replaced in tests.
    public struct Sources: Sendable {
        /// Whether the app at this path carries the extension with this identifier.
        public var carries: @Sendable (_ app: String, _ identifier: String) -> Bool
        /// Whether something lies at this path.
        public var exists: @Sendable (String) -> Bool
        /// Asks the Finder to move the app to the Trash. Blocks while macOS asks.
        public var trash: @Sendable (String) -> TrashResult
        /// What macOS lists for the extension now.
        public var state: @Sendable (String) -> ExtensionState
        /// Waits between two looks at the list.
        public var pause: @Sendable () -> Void
        /// LaunchKeeper's own bundle path — never moved to the Trash.
        public var ownPath: String

        /// The identifiers of all system extensions an app carries — macOS
        /// removes every one of them with the app, so the question names them.
        public static func extensions(in app: String) -> [String] {
            let names = (try? FileManager.default.contentsOfDirectory(atPath: app + "/Contents/Library/SystemExtensions")) ?? []
            return names.filter { $0.hasSuffix(".dext") || $0.hasSuffix(".systemextension") }
                .map { ($0 as NSString).deletingPathExtension }.sorted()
        }

        /// Creates the sources.
        public init(carries: @escaping @Sendable (String, String) -> Bool,
                    exists: @escaping @Sendable (String) -> Bool,
                    trash: @escaping @Sendable (String) -> TrashResult,
                    state: @escaping @Sendable (String) -> ExtensionState,
                    pause: @escaping @Sendable () -> Void,
                    ownPath: String) {
            self.carries = carries; self.exists = exists; self.trash = trash
            self.state = state; self.pause = pause; self.ownPath = ownPath
        }

        /// The real Mac.
        public static let live = Sources(
            carries: { app, identifier in
                let base = app + "/Contents/Library/SystemExtensions/" + identifier
                return ["dext", "systemextension"].contains { FileManager.default.fileExists(atPath: base + "." + $0) }
            },
            exists: { FileManager.default.fileExists(atPath: $0) },
            trash: { app in
                // The path is an ARGUMENT of the script (`item 1 of argv`),
                // never part of its text. The call returns only after the
                // user answered macOS's password dialog, and AppleScript
                // itself gives up after two minutes unless told otherwise —
                // the Finder would go on alone. So: an hour, and the
                // runner's limit just above it.
                let result = SystemCommandRunner().run(
                    command: "/usr/bin/osascript",
                    arguments: ["-e", "on run argv",
                                "-e", "with timeout of 3600 seconds",
                                "-e", "tell application \"Finder\" to delete ((POSIX file (item 1 of argv)) as alias)",
                                "-e", "end timeout",
                                "-e", "end run", "--", app],
                    timeout: 3660)
                return ExtensionRemovalModel.trashResult(exitCode: result.exitCode, stderr: result.stderr)
            },
            state: { identifier in
                let listed = SystemCommandRunner().run(command: "/usr/bin/systemextensionsctl", arguments: ["list"],
                                                       timeout: 30)
                guard listed.exitCode == 0 else { return .unknown }
                return ExtensionRemovalModel.state(of: identifier,
                                                   in: SystemExtensionParser.parse(listed.stdout).records)
            },
            pause: { Thread.sleep(forTimeInterval: 2) },
            ownPath: Bundle.main.bundlePath)
    }

    /// What was removed last, for the message that outlives the entry's
    /// detail (the entry leaves the inventory when the removal worked).
    public struct Report: Identifiable, Equatable, Sendable {
        /// The extension's bundle identifier.
        public let identifier: String
        /// The app's bundle path.
        public let app: String
        /// How it ended.
        public let outcome: Outcome
        /// One report per extension.
        public var id: String { identifier }
    }

    /// The extension being removed, if a removal is under way.
    public private(set) var running: String?
    /// The last result; the window shows it and clears it.
    public var report: Report?

    @ObservationIgnored private let sources: Sources

    /// Creates the model.
    /// - Parameter sources: What it runs; the real Mac by default.
    public init(sources: Sources = .live) {
        self.sources = sources
    }

    /// Asks the Finder to move the app to the Trash and reads the result.
    /// - Parameters:
    ///   - app: Bundle path of the app that carries the extension.
    ///   - identifier: The extension's bundle identifier.
    public func remove(app: String, identifier: String) async {
        guard running == nil else { return }
        running = identifier
        let sources = sources
        // The Finder call blocks for as long as macOS asks — never on the main actor.
        let outcome = await withCheckedContinuation { (continuation: CheckedContinuation<Outcome, Never>) in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: Self.perform(app: app, identifier: identifier, sources: sources))
            }
        }
        running = nil
        report = Report(identifier: identifier, app: app, outcome: outcome)
    }

    /// The whole removal, blocking: check, ask the Finder, read the list.
    /// - Parameters:
    ///   - app: Bundle path of the app.
    ///   - identifier: The extension's bundle identifier.
    ///   - sources: What to run.
    ///   - looks: How often the list is read before giving up (macOS takes
    ///     a moment to drop an extension).
    /// - Returns: How it ended.
    nonisolated static func perform(app: String, identifier: String, sources: Sources, looks: Int = 15) -> Outcome {
        if let reason = refusal(app: app, identifier: identifier, sources: sources) { return .refused(reason) }
        let answer = sources.trash(app)
        // What counts is where the app is, not what the Finder said.
        guard !sources.exists(app) else {
            switch answer {
            case .notAllowed: return .notAllowed
            case .cancelled: return .cancelled
            case .noAnswer: return .open
            case .failed(let message): return .failed(message)
            case .moved: return .failed("the Finder reported success, but the app is still in place")
            }
        }
        var last = ExtensionState.unknown
        for look in 0..<max(1, looks) {
            if look > 0 { sources.pause() }
            last = sources.state(identifier)
            if last == .gone { return .removed }
            if last == .leavingAtRestart { return .afterRestart }
            // `.leaving` is a state in between: usually gone a moment later.
        }
        switch last {
        case .leaving, .leavingAtRestart: return .afterRestart
        case .unknown: return .unchecked
        case .gone: return .removed
        case .present: return .extensionStays
        }
    }

    /// Why nothing is tried, or `nil` when the request is in order.
    nonisolated static func refusal(app: String, identifier: String, sources: Sources) -> String? {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.-_")
        guard !identifier.isEmpty, identifier.unicodeScalars.allSatisfy(allowed.contains), !identifier.contains("..") else {
            return "not a bundle identifier"
        }
        let path = (app as NSString).standardizingPath
        guard path == app, path.hasPrefix("/"), path.hasSuffix(".app") else { return "not an app bundle path" }
        // An app inside another app: the Finder would take only the inner
        // one and leave the outer one broken.
        guard !path.contains(".app/") else { return "the app lies inside another app" }
        // A copy in a Trash or on another volume is not the installed app —
        // and on a volume without a Trash the Finder deletes at once.
        guard !path.contains("/.Trash/"), !path.contains("/.Trashes/"), !path.hasPrefix("/Volumes/") else {
            return "the app is in the Trash or on another volume"
        }
        // A link would be followed by the Finder to wherever it points.
        guard (path as NSString).resolvingSymlinksInPath == path else { return "the app's path is a link" }
        let own = ((sources.ownPath as NSString).standardizingPath as NSString).resolvingSymlinksInPath
        guard path.caseInsensitiveCompare(own) != .orderedSame else { return "LaunchKeeper does not remove itself" }
        guard sources.exists(path) else { return "the app is not at this place any more" }
        guard sources.carries(path, identifier) else { return "the app at this place does not carry this extension" }
        return nil
    }

    /// The Finder's answer from `osascript`'s exit code and error text.
    nonisolated static func trashResult(exitCode: Int32, stderr: String) -> TrashResult {
        if exitCode == 0 { return .moved }
        // -1743: not authorised to send Apple events; -128: user cancelled.
        if stderr.contains("(-1743)") { return .notAllowed }
        if stderr.contains("(-128)") { return .cancelled }
        // -1712: the Apple event timed out; -2: the runner stopped osascript.
        // Either way the Finder may still be waiting for the user.
        if stderr.contains("(-1712)") || exitCode == -2 { return .noAnswer }
        return .failed(stderr.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// What the parsed list says about one extension.
    nonisolated static func state(of identifier: String, in records: [SystemExtensionRecord]) -> ExtensionState {
        let mine = records.filter { $0.bundleIdentifier == identifier }
        if mine.isEmpty { return .gone }
        // An older copy may wait for removal next to a live one: the live one decides.
        guard mine.allSatisfy({ $0.state.contains("uninstall") }) else { return .present }
        return mine.allSatisfy { $0.state.contains("on reboot") } ? .leavingAtRestart : .leaving
    }
}
