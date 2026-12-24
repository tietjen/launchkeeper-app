//
//  ExtensionRemovalViews.swift
//  LaunchKeeper — "Mit App entfernen" for system extensions: the question
//  before, and the message after. The message hangs on the window, not on
//  the entry's detail — the entry leaves the inventory when it worked.
//

import SwiftUI
import AppCore

/// The button of the next step "Mit App entfernen": asks first, then lets
/// the model ask the Finder, and reads the inventory again.
struct ExtensionRemovalButton: View {
    /// Bundle path of the app that carries the extension.
    let app: String
    /// The extension's bundle identifier.
    let identifier: String
    @Environment(ExtensionRemovalModel.self) private var removal
    @Environment(InventoryStore.self) private var store
    /// The question before anything happens.
    @State private var asking = false

    private var name: String { ((app as NSString).lastPathComponent as NSString).deletingPathExtension }

    /// What exactly goes: the app by its full path, and every extension it
    /// carries — macOS removes all of them, not only the one clicked.
    private var question: String {
        var carried = ExtensionRemovalModel.Sources.extensions(in: app)
        if !carried.contains(identifier) { carried.insert(identifier, at: 0) }
        return String(localized: "App: \(app)\nErweiterungen, die macOS mit entfernt: \(carried.joined(separator: ", "))\n\nDer Finder legt die App in den Papierkorb; macOS fragt nach dem Administrator-Passwort und entfernt die Erweiterung. Beim ersten Mal fragt macOS außerdem, ob LaunchKeeper den Finder steuern darf. Geräte, die diesen Treiber oder diese Erweiterung brauchen, funktionieren danach nicht mehr.")
    }

    var body: some View {
        if removal.running == identifier {
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("macOS fragt …").foregroundStyle(.secondary)
            }
        } else {
            Button("Entfernen…") { asking = true }
                .disabled(removal.running != nil)
                .help("Fragt erst nach — der Finder legt die App dann in den Papierkorb.")
                .confirmationDialog(Text(verbatim: String(localized: "\(name) in den Papierkorb legen und die Erweiterung entfernen?")),
                                    isPresented: $asking) {
                    Button("In den Papierkorb legen", role: .destructive) {
                        let removal = removal, store = store
                        Task {
                            await removal.remove(app: app, identifier: identifier)
                            // The extension, the app and its other entries may be gone now.
                            await store.refresh(reuseBTM: true, reason: .action)
                        }
                    }
                    Button("Abbrechen", role: .cancel) {}
                } message: {
                    Text(verbatim: question)
                }
        }
    }
}

/// Shows the result of a removal on the window.
struct ExtensionRemovalReport: ViewModifier {
    @Environment(ExtensionRemovalModel.self) private var removal

    func body(content: Content) -> some View {
        content.alert(Text(verbatim: removal.report.map(Self.title) ?? ""),
                      isPresented: Binding(get: { removal.report != nil }, set: { if !$0 { removal.report = nil } }),
                      presenting: removal.report) { report in
            if report.outcome == .notAllowed, let url = URL(string: Self.automationPane) {
                Button("Systemeinstellungen öffnen") { NSWorkspace.shared.open(url) }
            }
            Button("OK", role: .cancel) {}
        } message: { report in
            Text(verbatim: Self.message(report))
        }
    }

    /// System Settings › Privacy & Security › Automation.
    static let automationPane = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"

    /// The headline: did it work?
    static func title(_ report: ExtensionRemovalModel.Report) -> String {
        switch report.outcome {
        case .removed: return String(localized: "Erweiterung entfernt")
        case .afterRestart: return String(localized: "Wird beim Neustart entfernt")
        case .extensionStays: return String(localized: "Erweiterung noch vorhanden")
        case .unchecked: return String(localized: "App im Papierkorb — Ergebnis ungeprüft")
        case .open: return String(localized: "Ergebnis offen")
        case .cancelled, .notAllowed, .refused, .failed: return String(localized: "Nichts geändert")
        }
    }

    /// What happened, and what to do now.
    static func message(_ report: ExtensionRemovalModel.Report) -> String {
        let name = ((report.app as NSString).lastPathComponent as NSString).deletingPathExtension
        let id = report.identifier
        switch report.outcome {
        case .removed:
            return String(localized: "macOS führt \(id) nicht mehr. \(name) liegt im Papierkorb.")
        case .afterRestart:
            return String(localized: "macOS hat \(id) zum Entfernen vorgemerkt; ganz weg ist sie nach dem nächsten Neustart. \(name) liegt im Papierkorb.")
        case .extensionStays:
            return String(localized: "\(name) liegt im Papierkorb, aber macOS führt \(id) weiter. Lege die App aus dem Papierkorb zurück und entferne die Erweiterung in der App selbst — oder ziehe die App von Hand in den Papierkorb.")
        case .unchecked:
            return String(localized: "\(name) liegt im Papierkorb. Ob macOS \(id) entfernt hat, ließ sich nicht lesen — „Jetzt prüfen“ zeigt den Stand.")
        case .open:
            return String(localized: "Der Finder hat nicht rechtzeitig geantwortet — vielleicht wartet macOS noch auf dein Passwort. Beantwortest du die Abfrage, entfernt macOS \(id) trotzdem. „Jetzt prüfen“ zeigt danach den Stand.")
        case .cancelled:
            return String(localized: "Die Abfrage wurde abgebrochen. \(name) liegt an ihrem Platz, die Erweiterung ist unverändert.")
        case .notAllowed:
            return String(localized: "macOS erlaubt LaunchKeeper nicht, den Finder zu steuern. Erlauben unter Systemeinstellungen › Datenschutz & Sicherheit › Automation bei LaunchKeeper — oder \(name) von Hand in den Papierkorb ziehen.")
        case .refused(let reason):
            return String(localized: "LaunchKeeper hat nichts versucht: \(reason). „Jetzt prüfen“ liest den Stand neu.")
        case .failed(let reason):
            return String(localized: "Der Finder meldet: \(reason)")
        }
    }
}
