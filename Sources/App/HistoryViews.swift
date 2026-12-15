//
//  HistoryViews.swift
//  LaunchKeeper — the history view (v2 Phase 2): what was really executed,
//  by day, with filters, and the way to the quarantine entry of a run.
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// The history: one row per executed action — the app's, the helper's and
/// the Terminal's — newest day first.
struct HistoryPane: View {
    @Environment(HistoryModel.self) private var model
    @Environment(QueueModel.self) private var queue

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            PaneIntro(text: "Was wirklich ausgeführt wurde — von der App, vom Hilfsprogramm und im Terminal. Pläne ohne Ausführung stehen hier nicht. Wähle eine Zeile: rechts stehen Ergebnis, Meldung und der Weg zum Quarantäne-Eintrag.")
                .padding(12)
            HStack {
                Picker("Zeitraum", selection: $model.span) {
                    ForEach(HistoryModel.Span.allCases) { Text($0.title).tag($0) }
                }
                Picker("Aktion", selection: $model.actionFilter) {
                    Text("Alle Aktionen").tag(String?.none)
                    ForEach(model.actions, id: \.self) { Text(HistoryText.action($0)).tag(String?.some($0)) }
                }
                Picker("Ergebnis", selection: $model.outcomeFilter) {
                    Text("Alle Ergebnisse").tag(HistoryOutcome?.none)
                    ForEach(HistoryOutcome.allCases, id: \.self) { Text(HistoryText.outcome($0)).tag(HistoryOutcome?.some($0)) }
                }
                Spacer()
            }
            .labelsHidden()
            .padding(.horizontal, 12).padding(.bottom, 8)
            if model.unreadableLines > 0 {
                Label("\(model.unreadableLines) Zeilen im Verlauf waren nicht lesbar und sind übersprungen.",
                      systemImage: "exclamationmark.triangle")
                    .font(.callout).foregroundStyle(.orange)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12).padding(.bottom, 8)
            }
            let days = model.days
            if days.isEmpty {
                ContentUnavailableView(
                    model.records.isEmpty ? "Noch kein Verlauf" : "Nichts passt zum Filter",
                    systemImage: "clock.arrow.circlepath",
                    description: Text(model.records.isEmpty
                        ? "Sobald LaunchKeeper etwas ausführt — hier oder im Terminal —, steht es in dieser Liste. Der Verlauf beginnt mit Version 1.4."
                        : "Im gewählten Zeitraum gibt es Einträge, aber keinen mit dieser Aktion und diesem Ergebnis."))
            } else {
                List(selection: $model.selection) {
                    ForEach(days) { day in
                        Section(day.id.formatted(.dateTime.weekday(.wide).day().month(.wide).year())) {
                            ForEach(day.records) { HistoryRow(record: $0).tag($0.id) }
                        }
                    }
                }
            }
        }
        .toolbar {
            Button { model.reload() } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                .help("Verlauf neu laden — liest die Verlaufsdateien erneut, z. B. nach einem Lauf im Terminal.")
        }
        .onAppear { model.reload() }
        .onChange(of: model.span) { model.reload() }
        // A queue run that ends while this view is open belongs in it at once.
        .onChange(of: queue.phase) { _, phase in if phase == .idle { model.reload() } }
    }
}

/// One history row: outcome symbol, action and target, time and who ran it.
struct HistoryRow: View {
    let record: HistoryRecord

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: Self.symbol(record.outcome))
                .foregroundStyle(Self.color(record.outcome))
                .help(HistoryText.outcome(record.outcome))
                .accessibilityLabel(HistoryText.outcome(record.outcome))
            VStack(alignment: .leading, spacing: 2) {
                Text(HistoryText.action(record.action)).fontWeight(.medium)
                Text(HistoryText.target(record)).font(.callout).foregroundStyle(.secondary)
                    .lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            Text(record.time.formatted(date: .omitted, time: .shortened))
                .font(.callout).foregroundStyle(.secondary).monospacedDigit()
        }
    }

    /// SF Symbol for an outcome.
    static func symbol(_ outcome: HistoryOutcome) -> String {
        switch outcome {
        case .ok: return "checkmark.circle.fill"
        case .failed: return "xmark.octagon.fill"
        case .refused: return "hand.raised.fill"
        }
    }

    /// Colour for an outcome — the symbol differs too, colour is not the only sign.
    static func color(_ outcome: HistoryOutcome) -> Color {
        switch outcome {
        case .ok: return .green
        case .failed: return .red
        case .refused: return .orange
        }
    }
}

/// Detail of one history record.
struct HistoryDetail: View {
    let record: HistoryRecord
    /// Opens the quarantine view at an entry.
    let showQuarantine: (String) -> Void
    @Environment(QuarantineModel.self) private var quarantine
    @Environment(InventoryStore.self) private var store

    var body: some View {
        Form {
            Section {
                Text(HistoryText.action(record.action)).font(.title3).bold()
                LabeledContent("Ziel") { Text(record.target).textSelection(.enabled) }
                LabeledContent("Ergebnis") {
                    Label(HistoryText.outcome(record.outcome), systemImage: HistoryRow.symbol(record.outcome))
                        .foregroundStyle(HistoryRow.color(record.outcome))
                }
                LabeledContent("Zeit", value: record.time.formatted(date: .abbreviated, time: .standard))
                LabeledContent("Ausgeführt von", value: HistoryText.tool(record.tool))
            }
            if record.outcome != .ok {
                Section(record.outcome == .refused ? "Abgelehnt" : "Fehlgeschlagen") {
                    let status: QueueItem.Status = record.outcome == .refused
                        ? .refused(record.detail ?? "") : .failed(record.detail ?? "")
                    if let hint = QueueFailureHint.explain(status) { Text(hint.text) }
                    if record.outcome == .refused {
                        Text("Bei einer Ablehnung wurde nichts geändert.").font(.callout).foregroundStyle(.secondary)
                    }
                    if let detail = record.detail, !detail.isEmpty {
                        LabeledContent("Meldung") { Text(detail).font(.caption.monospaced()).textSelection(.enabled) }
                    }
                }
            }
            if let name = record.quarantine {
                Section("Quarantäne") {
                    LabeledContent("Eintrag") { Text(name).font(.caption.monospaced()).textSelection(.enabled) }
                    if quarantine.entries.contains(where: { $0.name == name }) {
                        Button("In der Quarantäne zeigen") { showQuarantine(name) }
                    } else {
                        Text("Diesen Eintrag gibt es nicht mehr — er wurde endgültig gelöscht oder war leer.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            if let key = record.key, store.row(for: key) != nil {
                Section { Button("Im Inventar zeigen") { store.reveal(key: key) } }
            }
        }
        .formStyle(.grouped)
        .onAppear { quarantine.reload() }
    }
}

/// Settings: how long the history is kept.
struct HistorySettingsSection: View {
    @Environment(HistoryModel.self) private var model
    @State private var failure: String?
    /// A shorter retention that would delete months, waiting for a yes.
    @State private var pending: PendingRetention?

    /// A retention change that deletes something.
    private struct PendingRetention: Identifiable {
        let months: Int
        let removed: [String]
        var id: Int { months }
    }

    /// The choices offered; the stored value is added when it is another one
    /// (set in the Terminal with `launchkeeper history --keep-months`).
    private var choices: [Int] {
        let standard = [3, 6, 12, 24, 0]
        return standard.contains(model.keepMonths) ? standard : [model.keepMonths] + standard
    }

    var body: some View {
        Section("Verlauf") {
            Picker("Aufbewahren", selection: Binding(get: { model.keepMonths }, set: { months in
                // Shortening deletes at once and for good — ask first when
                // it would really remove something (review 2026-12-15).
                let removed = model.monthsRemoved(byKeeping: months)
                if removed.isEmpty {
                    failure = model.setKeepMonths(months)
                } else {
                    pending = PendingRetention(months: months, removed: removed)
                }
            })) {
                ForEach(choices, id: \.self) { Text(HistoryText.keep($0)).tag($0) }
            }
            .confirmationDialog("Älteren Verlauf löschen?",
                                isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }),
                                presenting: pending) { change in
                Button("Löschen und \(HistoryText.keep(change.months)) aufbewahren", role: .destructive) {
                    failure = model.setKeepMonths(change.months)
                }
            } message: { change in
                Text("Mit dieser Einstellung wird der Verlauf von \(change.removed.first ?? "") bis \(change.removed.last ?? "") sofort und endgültig gelöscht. Die Quarantäne bleibt unberührt.")
            }
            Text("Der Verlauf hält fest, was LaunchKeeper ausgeführt hat — in der App und im Terminal. Ältere Monate werden als Ganzes gelöscht; die Quarantäne und ihre Einträge bleiben davon unberührt.")
                .font(.callout).foregroundStyle(.secondary)
            if let failure { Text(failure).font(.callout).foregroundStyle(.red) }
            Button("Im Finder zeigen") { revealInFinder(model.directory) }
        }
        .onAppear { model.reload() }
    }
}
