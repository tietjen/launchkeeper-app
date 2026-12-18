//
//  LedgerServiceViews.swift
//  LaunchKeeper — the per-user ledger service (ledger project, Phase 2):
//  its registration with macOS and its section in Settings.
//

import SwiftUI
import ServiceManagement
import AppCore
import HelperShared
import LaunchKeeperKit

/// Registers the ledger agent with macOS (`SMAppService.agent`).
///
/// The agent's launchd plist lies in the app bundle
/// (`Contents/Library/LaunchAgents`). Registering it makes macOS show
/// "LaunchKeeper" under Login Items and start the agent at once and at
/// every login; nothing is copied anywhere.
@MainActor
final class LedgerServiceControl: LedgerServiceControlling {
    private var service: SMAppService { SMAppService.agent(plistName: AgentIdentity.agentPlistName) }

    var registration: LedgerServiceRegistration {
        switch service.status {
        case .enabled: return .on
        case .requiresApproval: return .needsApproval
        case .notRegistered: return .off
        case .notFound: return .unavailable
        @unknown default: return .unavailable
        }
    }

    func register() throws { try service.register() }

    func unregister() async throws {
        // The completion-handler form keeps the (non-Sendable) SMAppService
        // on the main actor — see `HelperStatus.unregister`.
        let service = self.service
        let failure: Error? = await withCheckedContinuation { continuation in
            service.unregister { error in continuation.resume(returning: error) }
        }
        if let failure { throw failure }
    }
}

/// Settings section "App-Protokoll": turns the service on and off and says how it is doing.
struct LedgerServiceSettingsSection: View {
    @Environment(LedgerServiceModel.self) private var service
    @Environment(BackgroundWatchModel.self) private var background

    var body: some View {
        Section("App-Protokoll") {
            Toggle("Protokoll im Hintergrund führen",
                   isOn: Binding(get: { service.isOn }, set: { on in
                       Task {
                           await service.set(on)
                           // Nobody watches without the service: its reference goes,
                           // so a later start does not report what happened in between.
                           // (Only when it really went off — a failed attempt
                           // leaves the service running and its reference in use.)
                           if !on && !service.isOn { background.serviceTurnedOff() }
                       }
                   }))
                .disabled(service.registration == .unavailable)
            LabeledContent("Zustand", value: LedgerServiceText.state(service.condition))
            if service.condition == .running || service.condition.isOutdated, let status = service.status {
                LabeledContent("Festplattenvollzugriff des Dienstes", value: LedgerServiceText.access(status.fullDiskAccess))
                if status.fullDiskAccess != FullDiskAccess.granted.rawValue {
                    Text("Ohne Festplattenvollzugriff schaut der Dienst nicht in die Container anderer Apps: Was nur dort zu erkennen ist, trägt er nicht ein — und was schon eingetragen ist, lässt er unverändert stehen. macOS vergibt den Zugriff je Programm; taucht der Dienst unter Systemeinstellungen › Datenschutz & Sicherheit › Festplattenvollzugriff auf, lässt er sich dort einschalten.")
                        .font(.callout).foregroundStyle(.secondary)
                }
            }
            if service.restartFailed {
                Label("Der Dienst ließ sich nach dem Neustart nicht wieder einschalten. Schalte ihn hier noch einmal ein.",
                      systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
            }
            if let ledger = service.ledger {
                LabeledContent("Zuletzt abgeglichen") {
                    Text("\(AppsText.date(ledger.lastUpdate)) — Apps: \(ledger.summary.apps), Einträge: \(ledger.summary.entries)")
                }
            }
            Text("Ein kleiner Dienst startet bei der Anmeldung und läuft auch, wenn LaunchKeeper geschlossen ist. Er merkt sich je App, was zu ihr gehört und seit wann — und was eine gelöschte App zurückgelassen hat. Er liest nur die Programmordner und die Library, schreibt nur sein eigenes Protokoll, hat keine Administratorrechte und nimmt keine Befehle entgegen. Deine Ordner (Dokumente, Schreibtisch, Downloads …) liest er nie. macOS führt ihn unter Anmeldeobjekte als „LaunchKeeper“, und er steht auch in LaunchKeepers eigenem Inventar.")
                .font(.callout).foregroundStyle(.secondary)
            HStack {
                if service.registration == .needsApproval {
                    Button("In den Systemeinstellungen erlauben") { SMAppService.openSystemSettingsLoginItems() }
                }
                if case .outdated = service.condition {
                    Button("Dienst neu starten") { Task { await service.restart() } }
                        .help("Dienst neu starten — beendet den laufenden Dienst und startet den aus dieser App-Version.")
                }
                Button("Neu prüfen") { service.refresh() }
            }
            if let error = service.lastError { Text(error).foregroundStyle(.red).font(.callout) }
        }
        .onAppear { service.refresh() }
    }
}

/// Settings section "Beobachtung bei geschlossener App": the service's
/// autostart watch — its switch and what it says about itself.
struct BackgroundWatchSettingsSection: View {
    @Environment(LedgerServiceModel.self) private var service
    @Environment(BackgroundWatchModel.self) private var background

    var body: some View {
        Section("Beobachtung bei geschlossener App") {
            Toggle("Auch beobachten, wenn LaunchKeeper geschlossen ist",
                   isOn: Binding(get: { background.settings.background }, set: { on in
                       background.setBackground(on)
                       guard on else { return }
                       // The service shows notifications with the app's permission
                       // and never asks itself — so the app asks now, and hands
                       // over its "Mitteilung" switch.
                       WatchNotifier.requestPermission()
                       background.setNotify(UserDefaults.standard.bool(forKey: WatchSettings.notify))
                   }))
                .disabled(!service.isOn && !background.settings.background)
            if !service.isOn {
                Text("Das übernimmt der Dienst aus dem Abschnitt „App-Protokoll“ — schalte dort „Protokoll im Hintergrund führen“ ein.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            LabeledContent("Zustand", value: BackgroundWatchText.state(background.condition))
            if background.settings.background, let status = background.status, background.condition != .noService {
                if let last = status.lastCheck {
                    LabeledContent("Zuletzt geprüft") {
                        Text(status.entries.map { String(localized: "\(AppsText.date(last)) — Einträge im Vergleichsstand: \($0)") }
                             ?? AppsText.date(last))
                    }
                }
                if let outcome = status.notifications {
                    LabeledContent("Letzte Mitteilung des Dienstes", value: BackgroundWatchText.notification(outcome))
                }
                if !status.fileEvents {
                    Text("Dateiereignisse stehen dem Dienst nicht zur Verfügung — er prüft nur alle 30 Minuten.")
                        .font(.callout).foregroundStyle(.orange)
                }
                if let failure = status.lastFailure {
                    Text("Der Vergleichsstand ließ sich nicht speichern: \(failure)").font(.callout).foregroundStyle(.orange)
                }
            }
            Text("Der Dienst merkt sich den Stand der Autostart-Einträge auf der Platte und vergleicht ihn bei jeder Änderung an einer Autostart-Stelle, alle 30 Minuten und nach jeder Anmeldung — auch was installiert wurde, während du abgemeldet warst, fällt so auf. Neues und Geändertes meldet er als Mitteilung von LaunchKeeper; ein Klick öffnet den Eintrag (bei mehr als drei Änderungen auf einmal gibt es eine Mitteilung für alle, sie öffnet die Ansicht Beobachtung). Solange LaunchKeepers eigene Beobachtung läuft, überlässt er ihr das Melden. Er sieht etwas weniger als die App: Die Liste der Anmeldeobjekte von macOS (Hintergrundaufgaben) liest er nicht, weil macOS dafür nach Touch ID fragen würde, und er prüft keine Signaturen und öffnet nichts in deinen Ordnern.")
                .font(.callout).foregroundStyle(.secondary)
            if let error = background.lastError { Text(error).foregroundStyle(.red).font(.callout) }
        }
        // While the section is shown: the service answers a switch a
        // moment later, and its state must not stand still until then.
        .task {
            while !Task.isCancelled {
                background.refresh()
                try? await Task.sleep(for: .seconds(3))
            }
        }
    }
}

/// The background watch's states in words.
enum BackgroundWatchText {
    /// One line for Settings and the watch view.
    static func state(_ condition: BackgroundWatchModel.Condition) -> String {
        switch condition {
        case .off: return String(localized: "aus")
        case .noService: return String(localized: "eingeschaltet, aber es läuft kein Dienst")
        case .starting: return String(localized: "eingeschaltet — der Dienst liest das erste Inventar")
        case .skipped(let reason): return String(localized: "letzte Prüfung unvollständig, nicht verglichen: \(reason)")
        case .following: return String(localized: "bereit — gerade meldet LaunchKeepers eigene Beobachtung")
        case .watching: return String(localized: "beobachtet")
        }
    }

    /// What became of the service's last notification, from its status code.
    static func notification(_ outcome: String) -> String {
        switch outcome {
        case "handed-over": return String(localized: "an macOS übergeben")
        case "not-allowed": return String(localized: "nicht gesendet: macOS erlaubt LaunchKeeper keine Mitteilungen")
        case "no-bundle": return String(localized: "nicht verfügbar (kein App-Bundle)")
        default: return String(localized: "von macOS abgelehnt: \(outcome)")
        }
    }
}

/// The service's states in words.
enum LedgerServiceText {
    /// One line for Settings.
    static func state(_ condition: LedgerServiceModel.Condition) -> String {
        switch condition {
        case .off: return String(localized: "aus")
        case .needsApproval: return String(localized: "wartet auf deine Freigabe in den Systemeinstellungen")
        case .unavailable: return String(localized: "nicht gefunden — die App muss aus ihrem Bundle gestartet werden")
        case .silent: return String(localized: "eingeschaltet, aber es läuft kein Dienst")
        case .outdated(let running): return String(localized: "läuft noch in der älteren Version \(running)")
        case .running: return String(localized: "läuft")
        }
    }

    /// The service's Full Disk Access, as its status file names it.
    static func access(_ raw: String) -> String {
        switch FullDiskAccess(rawValue: raw) {
        case .granted: return String(localized: "erteilt")
        case .denied: return String(localized: "nicht erteilt")
        default: return String(localized: "unbekannt")
        }
    }
}

private extension LedgerServiceModel.Condition {
    /// `true` for `.outdated`, whatever version runs.
    var isOutdated: Bool {
        if case .outdated = self { return true }
        return false
    }
}
