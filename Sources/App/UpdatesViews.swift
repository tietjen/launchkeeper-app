//
//  UpdatesViews.swift
//  LaunchKeeper — the update check in the "Apps" view (update project,
//  Phase 2; kit 0.20): which apps have a newer version, where it would
//  come from, and whether that update could be verified.
//
//  The check asks the vendors' servers, so it runs only on the user's
//  click — and the first click says first whom it would ask. Where the
//  update can be verified, the section offers to install it (Phase 3,
//  `UpdateInstallViews.swift`).
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// The toolbar's part of the update check: the button that asks, and the
/// filter for apps with a newer version.
struct UpdateToolbarItems: View {
    @Environment(UpdatesModel.self) private var updates
    @Environment(AppsModel.self) private var apps
    /// Set after the first check: the explanation is shown once.
    @AppStorage("updateCheckExplained") private var explained = false
    /// Opens the explanation — presented by the pane, not by a toolbar
    /// item: one in the overflow menu could not present it.
    @Binding var asking: Bool

    var body: some View {
        @Bindable var updates = updates
        Toggle(isOn: $updates.onlyAvailable) { Label("Nur Apps mit Update", systemImage: "arrow.down.circle.fill") }
            .disabled(updates.availableCount == 0 && !updates.onlyAvailable)
            .help("Nur Apps mit Update — zeigt nur Apps, für die die letzte Prüfung eine neuere Version gefunden hat.")
        Button {
            if explained { Task { await updates.check() } } else { asking = true }
        } label: { Label("Nach Updates suchen", systemImage: "arrow.down.circle") }
            .disabled(updates.isChecking || apps.isLoading || !updates.prepared || updates.isPreparing
                      || updates.plan.asked == 0)
            .help("Nach Updates suchen — fragt die Update-Quellen der Apps (Feed des Herstellers, App Store, Homebrew), ob es eine neuere Version gibt. Lädt nichts herunter und ändert nichts.")
    }
}

/// Shown before the first check: how many apps, and every address that
/// would be asked.
struct UpdateConsentSheet: View {
    @Environment(UpdatesModel.self) private var updates
    @Environment(\.dismiss) private var dismiss
    @AppStorage("updateCheckExplained") private var explained = false

    var body: some View {
        let plan = updates.plan
        VStack(alignment: .leading, spacing: 12) {
            Text("Nach Updates suchen?").font(.title3).bold()
            Text(UpdatesText.consent(plan)).fixedSize(horizontal: false, vertical: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(plan.hosts, id: \.self) { host in
                        Text(verbatim: host).font(.callout.monospaced()).textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(8)
            }
            .frame(maxHeight: 180)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
            .accessibilityLabel(Text("Adressen, die gefragt würden"))
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Suchen") {
                    explained = true
                    dismiss()
                    Task { await updates.check() }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(updates.isChecking || updates.isPreparing || plan.asked == 0)
            }
        }
        .padding(20)
        .frame(width: 460)
    }
}

/// The line above the app list: what the last check found, or that one runs.
struct UpdateSummaryRow: View {
    @Environment(UpdatesModel.self) private var updates

    var body: some View {
        if updates.isChecking {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Frage die Update-Quellen von \(updates.plan.asked) Apps …").foregroundStyle(.secondary)
            }
        } else if let checked = updates.checkedAt {
            Label {
                Text(UpdatesText.summary(updates, checked: checked)).font(.callout).foregroundStyle(.secondary)
            } icon: {
                Image(systemName: "arrow.down.circle").foregroundStyle(.secondary)
            }
        }
    }
}

/// The mark in an app's row: a newer version is on offer.
struct UpdateBadge: View {
    let status: AppUpdateStatus

    var body: some View {
        Text("Update")
            .font(.caption)
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background(Color.accentColor.opacity(0.18), in: Capsule())
            .help(UpdatesText.versions(status))
            .accessibilityLabel(Text(UpdatesText.spoken(status)))
    }
}

/// The detail's "Update" section of one installed app.
struct UpdateSection: View {
    let app: AppIdentity
    @Environment(UpdatesModel.self) private var updates
    @Environment(UpdateInstallModel.self) private var installer

    var body: some View {
        Section("Update") {
            if let status = updates.status(for: app) {
                content(status)
            } else {
                Text(updates.prepared
                     ? "Die App hat sich seit der letzten Prüfung geändert — „Apps neu lesen“ und erneut suchen."
                     : "Lese, woher die Updates dieser App kommen …")
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private func content(_ status: AppUpdateStatus) -> some View {
        switch status.state {
        case .available:
            Label {
                Text(verbatim: UpdatesText.versions(status)).bold()
            } icon: {
                Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.accentColor)
            }
            source(status, asked: true)
            how(status)
            verdict(status)
            if let published = status.published {
                LabeledContent("Veröffentlicht") { Text(verbatim: published).textSelection(.enabled) }
            }
            if let notes = status.notes.flatMap(UpdateLinks.web) {
                Link(destination: notes) {
                    Label {
                        // The host is the source's word: shown as it is, never as markup.
                        HStack(spacing: 4) {
                            Text("Was ist neu")
                            Text(verbatim: "— " + (notes.host ?? "")).foregroundStyle(.secondary)
                        }
                    } icon: { Image(systemName: "safari") }
                }
                .help(notes.absoluteString)
            }
        case .current:
            Label("Aktuell: Die Quelle bietet nichts Neueres an.", systemImage: "checkmark.circle")
                .foregroundStyle(.secondary)
            source(status, asked: true)
        case .unknown:
            Label("Keine brauchbare Antwort der Quelle.", systemImage: "questionmark.circle")
                .foregroundStyle(.secondary)
            if let reason = status.reason {
                // The kit's own words (English), as `launchkeeper updates` prints them.
                Text(verbatim: reason).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
            }
            source(status, asked: true)
        case .noSource:
            Text("Keine bekannte Update-Quelle: Die App hat keinen Sparkle-Feed, stammt nicht aus dem App Store und wurde nicht mit Homebrew installiert. LaunchKeeper fragt für sie nirgends nach.")
                .foregroundStyle(.secondary)
        case .notChecked:
            Text("Noch nicht geprüft. „Nach Updates suchen“ in der Symbolleiste fragt die Quellen.")
                .foregroundStyle(.secondary)
            source(status, asked: false)
        }
    }

    /// Where the app's updates come from, and which server is asked.
    @ViewBuilder private func source(_ status: AppUpdateStatus, asked: Bool) -> some View {
        LabeledContent("Quelle") { Text(UpdatesText.source(status)) }
        if let host = status.asks {
            LabeledContent(asked ? "Gefragt wurde" : "Gefragt würde") { Text(verbatim: host).textSelection(.enabled) }
        }
    }

    /// The button that opens the update sheet; nothing runs before the
    /// sheet's own button.
    private func installButton(_ status: AppUpdateStatus) -> some View {
        Button("Aktualisieren…") { installer.target = UpdateInstallModel.Target(app: app, status: status) }
            .disabled(installer.isBusy)
            .help("Aktualisieren — zeigt erst, was geschieht. LaunchKeeper lädt das Update, prüft es und ersetzt die App nur, wenn alle Prüfungen bestehen.")
    }

    /// How the update is installed: by LaunchKeeper where it can be
    /// verified, otherwise by the user.
    @ViewBuilder private func how(_ status: AppUpdateStatus) -> some View {
        switch status.source {
        case .sparkle:
            if UpdateInstallModel.canInstall(status) {
                Text("Aktualisieren: LaunchKeeper kann das Update laden, prüfen und die App ersetzen — oder du aktualisierst in der App selbst.")
                installButton(status)
            } else {
                Text("Aktualisieren: in der App selbst — öffne sie und wähle dort „Nach Updates suchen“.")
            }
        case .appStore:
            Text("Aktualisieren: über den App Store.")
            if let link = status.download.flatMap(UpdateLinks.store) {
                Button("Im App Store zeigen") { NSWorkspace.shared.open(link) }
            }
        case .homebrew:
            if let token = status.facts.cask {
                let command = "brew upgrade --cask \(token)"
                Text("Aktualisieren: LaunchKeeper kann Homebrew das Update installieren lassen — oder du nimmst den Befehl im Terminal.")
                if UpdateInstallModel.canInstall(status) { installButton(status) }
                HStack {
                    Text(verbatim: command).font(.body.monospaced()).textSelection(.enabled)
                    Spacer()
                    Button("Befehl kopieren") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(command, forType: .string)
                    }
                }
            }
            if status.updatesItself {
                Text("Die App aktualisiert sich auch selbst. Homebrews Eintrag hinkt dann hinterher — vielleicht ist sie schon neuer, als Homebrew weiß.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        case .unknown:
            EmptyView()
        }
    }

    /// The pre-check: could this update be verified before it replaces the app?
    @ViewBuilder private func verdict(_ status: AppUpdateStatus) -> some View {
        switch status.verification {
        case .passed:
            Label("Vorprüfung bestanden: Dieses Update ließe sich prüfen, bevor es die App ersetzt — sichere Verbindung, Schlüssel in der installierten App, Signatur oder Prüfsumme für den Download. Heruntergeladen und geprüft wurde noch nichts.",
                  systemImage: "checkmark.shield")
                .font(.callout).foregroundStyle(.green)
        case .failed:
            Label("Nicht prüfbar: Dieses Update ließe sich nicht prüfen, bevor es die App ersetzt.",
                  systemImage: "exclamationmark.shield")
                .font(.callout).foregroundStyle(.orange)
            ForEach(status.concerns, id: \.self) { concern in
                Text(verbatim: "• " + UpdatesText.concern(concern)).font(.callout).foregroundStyle(.secondary)
            }
        case .store:
            Label("Der App Store prüft und installiert seine Updates selbst.", systemImage: "checkmark.shield")
                .font(.callout).foregroundStyle(.secondary)
        case .notAssessed:
            EmptyView()
        }
    }
}

/// The update check's words.
enum UpdatesText {
    /// "1.2 → 1.3" — the installed version and the one on offer.
    static func versions(_ status: AppUpdateStatus) -> String {
        let installed = status.facts.app.version ?? status.facts.build ?? "?"
        return "\(installed) → \(status.available ?? "?")"
    }

    /// The source in words.
    static func source(_ status: AppUpdateStatus) -> String {
        switch status.source {
        case .sparkle: return String(localized: "Feed des Herstellers (Sparkle)")
        case .appStore:
            return status.facts.mobile ? String(localized: "App Store (iPhone- oder iPad-App)") : String(localized: "Mac App Store")
        case .homebrew:
            return status.facts.cask.map { String(localized: "Homebrew (Cask \($0))") } ?? String(localized: "Homebrew")
        case .unknown: return String(localized: "unbekannt")
        }
    }

    /// What stands in the way of a verified update.
    static func concern(_ concern: UpdateConcern) -> String {
        switch concern {
        case .feedNotSecure: return String(localized: "Der Feed kommt nicht über eine sichere Verbindung (HTTPS): Unterwegs könnte jemand ein Update verstecken oder unterschieben.")
        case .noKey: return String(localized: "Die installierte App enthält keinen Update-Schlüssel, gegen den sich ein Download prüfen ließe.")
        case .downloadNotSecure: return String(localized: "Der Download kommt nicht über eine sichere Verbindung (HTTPS).")
        case .noSignature: return String(localized: "Der Feed nennt keine Signatur für den Download.")
        case .noChecksum: return String(localized: "Der Cask nennt keine Prüfsumme für den Download.")
        case .noDownload: return String(localized: "Der Feed nennt keinen Download.")
        }
    }

    /// The badge as VoiceOver reads it.
    static func spoken(_ status: AppUpdateStatus) -> String {
        String(localized: "Update von \(status.facts.app.version ?? status.facts.build ?? "?") auf \(status.available ?? "?")")
    }

    /// What the first check says before it asks anyone; the addresses
    /// themselves stand in a list below it.
    static func consent(_ plan: UpdatePlan) -> String {
        String(localized: "LaunchKeeper fragt die unten stehenden Adressen (\(plan.hosts.count)), ob es für deine Apps mit bekannter Update-Quelle (\(plan.asked)) eine neuere Version gibt. Jede Adresse erfährt dabei, dass die App auf einem Mac mit deiner IP-Adresse installiert ist; Apple bekommt die Kennungen deiner App-Store-Apps in einer Anfrage. Leitet eine Adresse weiter, erfährt es auch das Ziel. Apps ohne bekannte Quelle (\(plan.withoutSource)) werden nirgends angefragt. Es wird nichts heruntergeladen und nichts geändert. Die Prüfung läuft nur, wenn du sie startest.")
    }

    /// What the last check found, in one line — and what it did not cover:
    /// apps that came or changed after it.
    @MainActor static func summary(_ updates: UpdatesModel, checked: Date) -> String {
        let found = String(localized: "Geprüft \(AppsText.date(checked)): \(updates.availableCount) mit Update, \(updates.currentCount) aktuell, \(updates.unansweredCount) ohne Antwort, \(updates.plan.withoutSource) ohne bekannte Quelle. Nichts wurde heruntergeladen oder geändert.")
        guard updates.notCheckedCount > 0 else { return found }
        return found + " " + String(localized: "Seitdem dazugekommen oder geändert und noch nicht geprüft: \(updates.notCheckedCount).")
    }
}
