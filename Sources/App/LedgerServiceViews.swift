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

    var body: some View {
        Section("App-Protokoll") {
            Toggle("Protokoll im Hintergrund führen",
                   isOn: Binding(get: { service.isOn }, set: { on in Task { await service.set(on) } }))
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
