//
//  UpdateInstallViews.swift
//  LaunchKeeper — replacing an app with its newer version (update project,
//  Phase 3; kit 0.21): the sheet that verifies and replaces, and the sheet
//  that brings the old version back.
//
//  Both sheets say first what will happen and run nothing before a click.
//  The checks are the kit's and are shown in the kit's own words (English),
//  exactly as `launchkeeper update` prints them — one line per check, so
//  the user sees what held and what did not.
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// Verifies or installs the update of one app.
struct UpdateInstallSheet: View {
    let app: AppIdentity
    let status: AppUpdateStatus
    @Environment(UpdateInstallModel.self) private var installer
    @Environment(AppsModel.self) private var apps
    @Environment(QuarantineModel.self) private var quarantine
    @Environment(HistoryModel.self) private var history
    @Environment(QueueModel.self) private var queue
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let running = installer.job?.subject == app.path
        // The model keeps the result: it survives whatever the views
        // around this sheet do when the app list is read again.
        let result = installer.result(for: app)
        // "Verified" and "refused" changed nothing — the run can be started (again).
        let open = result == nil || result?.outcome == .verified || result?.outcome == .refused
        VStack(alignment: .leading, spacing: 14) {
            // The app's name is the bundle's word: never markup.
            Text(verbatim: String(localized: "\(app.name) aktualisieren")).font(.title2).bold()
            Text(verbatim: UpdatesText.versions(status)).font(.title3).foregroundStyle(.secondary)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let result {
                        UpdateResultView(result: result)
                    } else {
                        Text(UpdateInstallText.explanation(status)).fixedSize(horizontal: false, vertical: true)
                        Text(UpdateInstallText.limits(status)).font(.callout).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 140, maxHeight: 380)
            if running {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(installer.job?.kind == .apply
                         ? "Lade herunter, prüfe und ersetze … Das kann einige Minuten dauern."
                         : "Lade herunter und prüfe … Das kann einige Minuten dauern.")
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                if open {
                    Button(result == nil ? "Abbrechen" : "Schließen", role: .cancel) { dismiss() }
                        .keyboardShortcut(.cancelAction).disabled(running)
                    if result?.outcome != .verified, status.source == .sparkle {
                        Button("Nur prüfen") { start(.verify) }
                            .disabled(blocked)
                            .help("Nur prüfen — lädt das Update, führt alle Prüfungen durch und verwirft es wieder. Die App wird nicht angefasst.")
                    }
                    // No default action: Return must not replace an app.
                    Button(result?.outcome == .refused ? "Erneut versuchen" : "Aktualisieren") { start(.apply) }
                        .disabled(blocked)
                        .help(queue.phase != .idle ? String(localized: "Die Warteschlange läuft gerade — danach geht es weiter.") : "")
                } else {
                    Button("Fertig") { dismiss() }.keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(20)
        .frame(width: 600)
        // A running download and swap cannot be left behind by closing the
        // sheet — so when it does close, no run is under way and the result
        // has been read.
        .interactiveDismissDisabled(running)
        .onDisappear { if !installer.isBusy { installer.forget(path: app.path) } }
    }

    /// No run may start: one runs already, or the queue is working.
    private var blocked: Bool { installer.isBusy || queue.phase != .idle }

    /// Runs the kit and, when the app was replaced, reads the views again.
    private func start(_ mode: UpdateInstallMode) {
        Task {
            guard await installer.run(app, mode: mode) != nil else { return }
            // Also after a failure: a Homebrew run may have changed the app
            // although it did not end cleanly.
            if mode == .apply {
                await UpdateInstallText.reread(apps: apps, quarantine: quarantine, history: history)
            }
        }
    }
}

/// Brings the version an update replaced back: the plan first, then the swap.
struct UpdateUndoSheet: View {
    let entry: QuarantineManifest
    @Environment(UpdateInstallModel.self) private var installer
    @Environment(AppsModel.self) private var apps
    @Environment(QuarantineModel.self) private var quarantine
    @Environment(HistoryModel.self) private var history
    @Environment(QueueModel.self) private var queue
    @Environment(\.dismiss) private var dismiss
    /// The plan, then the result of the swap.
    @State private var result: UpdateInstallResult?
    /// `true` once the swap itself was run.
    @State private var applied = false
    /// The plan could not be made: another run was under way.
    @State private var busyElsewhere = false

    var body: some View {
        let running = installer.job?.subject == entry.name
        VStack(alignment: .leading, spacing: 14) {
            Text("Alte Version zurückholen").font(.title2).bold()
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let result {
                        UpdateResultView(result: result)
                    } else if busyElsewhere {
                        Text("Gerade läuft ein anderer Vorgang. Schließe diesen Dialog und versuche es danach noch einmal.")
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView().controlSize(.small)
                    }
                    if !applied {
                        Text("Die Version in der Quarantäne und die installierte tauschen die Plätze: Die neuere liegt danach in diesem Quarantäne-Eintrag. Daten, die die neue Version schon umgewandelt hat, kommen dabei nicht zurück. Die App darf nicht laufen.")
                            .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(minHeight: 140, maxHeight: 380)
            if running, installer.job?.kind == .undo {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Tausche die Versionen …").foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                if applied, !running {
                    Button("Fertig") { dismiss() }.keyboardShortcut(.defaultAction)
                } else {
                    Button("Abbrechen", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction).disabled(running)
                    // No default action: Return must not swap an app.
                    Button("Zurückholen") { swap() }
                        .disabled(installer.isBusy || queue.phase != .idle || result?.outcome != .planned)
                }
            }
        }
        .padding(20)
        .frame(width: 600)
        .interactiveDismissDisabled(running)
        .task {
            guard result == nil else { return }
            result = await installer.undo(entry: entry.name, apply: false)
            busyElsewhere = result == nil
        }
        .onDisappear { if !installer.isBusy { installer.forget(entry: entry.name) } }
    }

    /// Runs the swap and reads the views again. A refusal changed nothing:
    /// the plan's button stays away (the plan is stale), "Abbrechen" closes.
    private func swap() {
        Task {
            guard let done = await installer.undo(entry: entry.name, apply: true) else { return }
            result = done
            applied = done.outcome != .refused
            await UpdateInstallText.reread(apps: apps, quarantine: quarantine, history: history)
        }
    }
}

/// What a run said: the outcome, every check, and the kit's notes.
struct UpdateResultView: View {
    let result: UpdateInstallResult

    var body: some View {
        Label {
            Text(UpdateInstallText.outcome(result)).bold()
        } icon: {
            Image(systemName: UpdateInstallText.symbol(result.outcome)).foregroundStyle(UpdateInstallText.color(result.outcome))
        }
        if let reason = result.reason, result.outcome == .refused || result.outcome == .failed {
            // The kit's own words (English), as `launchkeeper update` prints them.
            Text(verbatim: reason).font(.callout).textSelection(.enabled)
        }
        if !result.checks.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(Array(result.checks.enumerated()), id: \.offset) { _, check in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Image(systemName: check.passed ? "checkmark.circle.fill" : "xmark.octagon.fill")
                            .foregroundStyle(check.passed ? .green : .red)
                            .accessibilityLabel(Text(check.passed ? "bestanden" : "nicht bestanden"))
                        Text(verbatim: check.detail.map { check.name + " — " + $0 } ?? check.name)
                            .font(.callout).textSelection(.enabled)
                    }
                }
            }
        }
        if let command = result.command, !command.isEmpty {
            Text(verbatim: command.joined(separator: " ")).font(.caption.monospaced()).textSelection(.enabled)
        }
        if !result.output.isEmpty {
            // What Homebrew printed: foreign text, shown as it is, bounded by the kit.
            Text(verbatim: result.output.joined(separator: "\n"))
                .font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                .padding(8).frame(maxWidth: .infinity, alignment: .leading)
                .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
        }
        ForEach(result.notes, id: \.self) { note in
            Text(verbatim: note).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
        }
        if result.outcome == .installed, result.quarantine != nil {
            Text("Die alte Version liegt in der Quarantäne. Dort holt „Alte Version zurückholen…“ sie wieder an ihren Platz.")
                .font(.callout).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The words of "verify / update / bring back".
enum UpdateInstallText {
    /// Reads the views again after an app was replaced or brought back. A
    /// read of the app list that was already under way saw the disk before
    /// the swap — it is waited for, then the list is read once more.
    @MainActor static func reread(apps: AppsModel, quarantine: QuarantineModel, history: HistoryModel) async {
        quarantine.reload()
        history.reload()
        while apps.isLoading { try? await Task.sleep(for: .milliseconds(100)) }
        await apps.reload()
        await quarantine.measure()
    }

    /// What "Aktualisieren" does, by source.
    static func explanation(_ status: AppUpdateStatus) -> String {
        switch status.source {
        case .homebrew:
            return String(localized: "LaunchKeeper lässt Homebrew das Update laden und installieren (brew upgrade --cask \(status.facts.cask ?? "")). Dabei laufen die Schritte, die der Cask selbst vorsieht. LaunchKeeper fragt nach keinem Passwort und gibt keines weiter; braucht ein Schritt eines, bricht er ab.")
        default:
            return String(localized: "LaunchKeeper lädt das Update vom Hersteller und ersetzt die App nur, wenn alle Prüfungen bestehen: Der Download trägt die Signatur des Schlüssels in der installierten App, es ist dieselbe App vom selben Hersteller in einer neueren Version, und macOS erkennt sie als von Apple geprüft (notarisiert) an. Die alte Version kommt in die Quarantäne und lässt sich von dort zurückholen.")
        }
    }

    /// What the run does not do, by source.
    static func limits(_ status: AppUpdateStatus) -> String {
        switch status.source {
        case .homebrew:
            return String(localized: "Homebrew hebt keine alte Version auf — hier gibt es keinen Rückweg über die Quarantäne. Die App darf nicht laufen. Wo dein Mac für sudo kein Passwort verlangt, kann ein Schritt des Casks trotzdem mit Administratorrechten laufen.")
        default:
            return String(localized: "Die App darf nicht laufen. Der Hersteller erfährt durch den Download, dass du das Update lädst. macOS prüft die neue Version beim ersten Start noch einmal und fragt dich, ob du sie öffnen willst. Möglicherweise bittet macOS vorher um die Erlaubnis, dass LaunchKeeper andere Apps ändern darf („App-Verwaltung“).")
        }
    }

    /// The outcome in one line.
    static func outcome(_ result: UpdateInstallResult) -> String {
        switch result.outcome {
        case .planned: return String(localized: "Geplant — noch nichts geändert.")
        case .verified: return String(localized: "Geprüft: Das Update besteht alle Prüfungen. Nichts wurde geändert.")
        case .installed: return String(localized: "Installiert: Version \(result.to ?? "?").")
        case .restored: return String(localized: "Zurückgeholt: Version \(result.to ?? "?").")
        case .refused: return String(localized: "Abgelehnt — nichts wurde geändert.")
        case .failed: return String(localized: "Fehlgeschlagen.")
        }
    }

    /// The outcome's symbol.
    static func symbol(_ outcome: UpdateInstallResult.Outcome) -> String {
        switch outcome {
        case .planned: return "list.bullet.clipboard"
        case .verified: return "checkmark.shield"
        case .installed, .restored: return "checkmark.circle.fill"
        case .refused: return "hand.raised"
        case .failed: return "exclamationmark.triangle.fill"
        }
    }

    /// The outcome's colour.
    static func color(_ outcome: UpdateInstallResult.Outcome) -> Color {
        switch outcome {
        case .planned: return .secondary
        case .verified, .installed, .restored: return .green
        case .refused: return .orange
        case .failed: return .red
        }
    }
}
