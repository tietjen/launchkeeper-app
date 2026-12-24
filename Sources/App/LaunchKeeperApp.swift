//
//  LaunchKeeperApp.swift
//  LaunchKeeper — app entry point.
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// The app: one window, the models it shares, and the refresh commands.
///
/// The models live here (not in the window) so they outlive a closed and
/// reopened window and a slow scan is not started twice.
@main
struct LaunchKeeperApp: App {
    /// Id of the main `Window` scene (its NSWindow identifiers start with it).
    static let mainWindowID = "main"

    /// The scanned inventory and the window's filter state.
    @State private var store: InventoryStore
    /// The watch (Phase 7): compares every scan, notifies new entries.
    @State private var watch: WatchModel
    /// Launch at login.
    @State private var loginItem = LoginItem()
    /// The work queue (Phase 10) and the ticks that feed it.
    @State private var queue: QueueModel
    @State private var marks = Marks()
    /// Opens entries from notifications and the menu bar.
    private let router: EntryRouter
    /// Keeps the notification delegate and the watch switch alive for the app's lifetime.
    private let notifier: WatchNotifier
    private let watchController: WatchController
    /// Sparkle (Phase 8); inert when not running from the release bundle.
    private let updater = Updater()
    /// Shows the menu-bar item while the watch is on.
    @AppStorage(WatchSettings.enabled) private var watchEnabled = false
    /// App leftovers; LaunchServices via AppKit comes from `LivePresence`.
    @State private var leftovers = LeftoversModel(sources: { LivePresence.sources() })
    /// The installed apps with their ledgers (kit 0.17).
    @State private var apps = AppsModel()
    /// Which apps have a newer version (kit 0.20) — asked only on a click.
    @State private var updates = UpdatesModel()
    /// Verifying and replacing an app, and the way back (kit 0.21) — only on a click.
    @State private var updateInstaller = UpdateInstallModel()
    /// Removing a system extension together with its app — only on a click.
    @State private var extensionRemoval = ExtensionRemovalModel()
    /// The per-user ledger service (ledger project, Phase 2).
    @State private var ledgerService = LedgerServiceModel(control: LedgerServiceControl())
    /// The service's autostart watch (v2 Phase 6): its switch and state.
    @State private var backgroundWatch: BackgroundWatchModel
    /// Quarantine entries shared with the CLI.
    @State private var quarantine: QuarantineModel = {
        let model = QuarantineModel()
        // Sizes of the root-owned quarantine come from the helper (0.3.0) —
        // set before the first measurement, not after the window is up.
        model.systemSizeReader = { HelperClient.quarantineSizes() }
        return model
    }()
    /// What was really executed — shared with the CLI (v2 Phase 2).
    @State private var history = HistoryModel()
    /// The privileged helper's registration state (Settings, action sheets).
    @State private var helper = HelperStatus()
    /// The introduction at launch and the help window (TJ 2026-09-30).
    @State private var tour: TourModel
    @State private var helpRouter = HelpRouter()
    /// Basic vs. expert detail view; same key as the toolbar toggle and `DetailView`.
    @AppStorage("expertMode") private var expertMode = false

    /// Wires store, watch, notifications and router; starts the watch when it was on.
    init() {
        UserDefaults.standard.register(defaults: [WatchSettings.notify: true])
        let store = InventoryStore(seen: .standard)
        // The window opens on the start page (v2 Phase 4).
        store.selection = .overview
        // Fresh BTM dumps through the helper, without Touch ID, when it is set up.
        store.quietBTMReader = { HelperClient.readBTM() }
        // The app tells the service that it runs and whether its own watch
        // is on; the service then leaves the reporting to the app.
        let watch = WatchModel(store: store, presence: AutostartWatchStore())
        let backgroundWatch = BackgroundWatchModel()
        _backgroundWatch = State(initialValue: backgroundWatch)
        let router = EntryRouter(store: store)
        let notifier = WatchNotifier(router: router) { UserDefaults.standard.bool(forKey: WatchSettings.notify) }
        watch.notifier = notifier
        _store = State(initialValue: store)
        _watch = State(initialValue: watch)
        // The queue's app-side engine shares the inventory's BTM dump.
        _queue = State(initialValue: QueueModel(local: EnginePerformer(btmCache: store.btmDumpCache,
                                                                       presence: { LivePresence.sources() },
                                                                       quietBTM: { HelperClient.readBTM() },
                                                                       history: HistoryStore(tool: "app"))))
        self.router = router
        self.notifier = notifier
        let tour = TourModel()
        tour.bringMainWindowToFront = { router.bringToFront() }
        _tour = State(initialValue: tour)
        watchController = WatchController(watch: watch, background: backgroundWatch)
    }

    var body: some Scene {
        // One main window (1.1.0): the inventory, the queue and the
        // introduction exist once — a second window only duplicated them.
        // Opening it again (menu bar, notification) brings this one forward.
        Window("LaunchKeeper", id: Self.mainWindowID) {
            ContentView()
                .environment(store)
                .environment(watch)
                .environment(queue)
                .environment(marks)
                .modifier(RegisterWindowOpener(router: router))
                .environment(leftovers)
                .environment(apps)
                .environment(updates)
                .environment(updateInstaller)
                .environment(extensionRemoval)
                .environment(ledgerService)
                .environment(backgroundWatch)
                .environment(quarantine)
                .environment(history)
                .environment(helper)
                .environment(notifier)
                .environment(tour)
                .environment(helpRouter)
                .frame(minWidth: 980, minHeight: 560)
                // First scan on launch; a full one, so the BTM dump is fresh.
                .task { await store.refresh(reason: .launch) }
                // After an update the old agent process would run on until the next login.
                .task { await ledgerService.restartIfOutdated() }
        }
        // ⌘R reuses the session's BTM dump (seconds), ⇧⌘R asks the daemon
        // again (can take minutes after it sat idle).
        .commands {
            // App menu: "Nach Updates suchen …" right below "Über LaunchKeeper".
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: updater.updater)
            }
            // "Darstellung" (the View menu): the detail mode, next to the sidebar commands.
            CommandGroup(after: .sidebar) {
                Toggle("Expertenmodus", isOn: $expertMode)
                    .keyboardShortcut("e", modifiers: [.command, .option])
            }
            CommandGroup(after: .toolbar) {
                Button("Neu einlesen") { Task { await store.refresh(reuseBTM: true) } }
                    .keyboardShortcut("r")
                Button("Vollständig neu einlesen") { Task { await store.refresh() } }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
            }
            HelpCommands(router: helpRouter, tour: tour)
        }
        // Help › LaunchKeeper-Hilfe (⌘?).
        Window("LaunchKeeper-Hilfe", id: HelpView.windowID) {
            HelpView().environment(helpRouter)
        }
        // ⌘, — the privileged helper's state and controls.
        Settings {
            HelperSettingsView(updater: updater.updater).environment(helper).environment(ledgerService).environment(backgroundWatch).environment(history).environment(quarantine).environment(loginItem).environment(notifier)
                .environment(tour).environment(helpRouter)
        }
        // While the watch is on: an eye in the menu bar, also with no window open.
        MenuBarExtra("LaunchKeeper", systemImage: "eye", isInserted: $watchEnabled) {
            WatchMenu(router: router).environment(watch)
        }
    }
}
