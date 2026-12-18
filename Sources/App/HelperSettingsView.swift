//
//  HelperSettingsView.swift
//  LaunchKeeper — Settings (⌘,): the privileged helper's state and controls,
//  the watch, launch at login and updates.
//

import SwiftUI
import AppCore
import HelperShared
import LaunchKeeperKit
import Sparkle

/// Shows whether the helper is registered and allowed, and sets it up or removes it.
struct HelperSettingsView: View {
    @Environment(HelperStatus.self) private var helper
    /// Sparkle's updater for the "Updates" section; `nil` outside the release bundle.
    let updater: SPUUpdater?

    var body: some View {
        Form {
            Section("Hilfsprogramm für Administratorrechte") {
                LabeledContent("Zustand", value: stateText)
                if let version = helper.version { LabeledContent("Version", value: version) }
                if helper.isOutdated {
                    // Helpers before 0.1.1 never exit by themselves, so only a restart helps.
                    Text("Es läuft noch eine ältere Version des Hilfsprogramms (\(helper.version ?? "?")). Bis zum Neustart führt LaunchKeeper darüber nichts aus.")
                        .font(.callout).foregroundStyle(.orange)
                    Button("Hilfsprogramm neu starten") { Task { await helper.restart() } }
                }
                Text("Änderungen an Systemdiensten, Dateien in /Library, der Firewall und Paket-Deinstallationen brauchen Administratorrechte. LaunchKeeper führt sie über dieses Hilfsprogramm aus — nur nach Touch ID oder Passwort, jedes Mal neu, und nur Aktionen, die dieselbe Prüfung wie die Kommandozeile bestehen. Es nimmt keine Befehle entgegen, nur „was mit welchem Eintrag“.")
                    .font(.callout).foregroundStyle(.secondary)
                HStack {
                    switch helper.status {
                    case .enabled:
                        Button("Entfernen", role: .destructive) { Task { await helper.unregister() } }
                    case .requiresApproval:
                        Button("In den Systemeinstellungen erlauben") { helper.openSettings() }
                    default:
                        Button("Einrichten") { helper.register() }
                    }
                    Button("Neu prüfen") { helper.refresh() }
                }
                if helper.status == .requiresApproval {
                    Text("Erlaube „LaunchKeeper“ in Systemeinstellungen › Allgemein › Anmeldeobjekte & Erweiterungen unter „Im Hintergrund erlauben“, dann „Neu prüfen“.")
                        .font(.callout)
                }
                if let error = helper.lastError { Text(error).foregroundStyle(.red).font(.callout) }
            }
            AccessSettingsSection()
            WatchSettingsSection()
            BackgroundWatchSettingsSection()
            LedgerServiceSettingsSection()
            HistorySettingsSection()
            QuarantineSettingsSection()
            HelpSettingsSection()
            UpdateSettingsSection(updater: updater)
        }
        .formStyle(.grouped)
        .frame(width: 520)
        .onAppear { helper.refresh() }
    }

    private var stateText: String {
        switch helper.status {
        case .enabled: return String(localized: "eingerichtet und erlaubt")
        case .requiresApproval: return String(localized: "wartet auf deine Freigabe in den Systemeinstellungen")
        case .notRegistered: return String(localized: "nicht eingerichtet")
        case .notFound: return String(localized: "nicht gefunden — die App muss aus ihrem Bundle gestartet werden")
        @unknown default: return String(localized: "unbekannt")
        }
    }
}

/// Settings section "Festplattenvollzugriff": whether macOS lets the app
/// move other apps' data (containers of removed apps), and the way to the
/// setting. The app never asks for it at launch — only this section and a
/// blocked plan point to it (TJ, 2026-12-13).
struct AccessSettingsSection: View {
    /// The app's own Full Disk Access, probed when the section appears.
    @State private var access = FullDiskAccess.unknown

    var body: some View {
        Section("Festplattenvollzugriff") {
            LabeledContent("Zustand", value: PreflightText.describe(access))
            Text("macOS schützt die Daten anderer Apps in ~/Library/Containers — auch die Reste gelöschter Apps. Ohne Festplattenvollzugriff kann LaunchKeeper sie nicht in die Quarantäne verschieben; der Plan zeigt das vorher an und führt nichts aus. Alles andere geht ohne. Nach dem Erteilen LaunchKeeper neu starten.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                Button("In den Systemeinstellungen öffnen") {
                    if let url = URL(string: FullDiskAccess.settingsURL) { NSWorkspace.shared.open(url) }
                }
                Button("Neu prüfen") { access = FullDiskAccess.status() }
            }
        }
        .onAppear { access = FullDiskAccess.status() }
    }
}

/// Settings section "Hilfe": the introduction at launch, and the ways into help.
struct HelpSettingsSection: View {
    @Environment(TourModel.self) private var tour
    @Environment(HelpRouter.self) private var helpRouter
    @Environment(\.openWindow) private var openWindow
    @AppStorage(TourModel.showAtLaunchKey) private var showAtLaunch = true

    var body: some View {
        Section("Hilfe") {
            Toggle("Einführung beim Start zeigen", isOn: $showAtLaunch)
            HStack {
                Button("Einführung jetzt zeigen") {
                    // start() brings a main window in front of Settings (opens one if none).
                    tour.start()
                }
                .help("Einführung jetzt zeigen — erklärt Schritt für Schritt am Hauptfenster, wo was ist.")
                Button("Hilfe öffnen") {
                    helpRouter.topic = helpRouter.topic ?? .overview
                    openWindow(id: HelpView.windowID)
                }
                .help("Hilfe öffnen — alle Funktionen und Abläufe zum Nachlesen (⌘?).")
            }
        }
    }
}
