//
//  QueueViews.swift
//  LaunchKeeper — batch processing in the UI (Phase 10): marks in every
//  view, the batch panel in the detail column, and the work queue.
//

import SwiftUI
import AppCore
import LaunchKeeperKit
import HelperShared

// MARK: - Marks

/// What is ticked in each view. Separate sets, so ticks survive switching
/// views (TJ: collect in one view, continue in another).
@MainActor
@Observable
final class Marks {
    /// Inventory entries (all inventory slices share it — keys are unique).
    var entries: Set<String> = []
    /// Background rows, by `BackgroundEntry.id`.
    var background: Set<String> = []
    /// Installer packages, by receipt id.
    var packages: Set<String> = []
    /// Gone apps, by bundle id.
    var leftovers: Set<String> = []
    /// Quarantine entries, by name.
    var quarantine: Set<String> = []

    /// Ticks rows of one view — "Alle ankreuzen" passes the rows the view
    /// shows right now, so a filter or a search narrows what gets ticked.
    func tick(_ ids: some Sequence<String>, in set: ReferenceWritableKeyPath<Marks, Set<String>>) {
        self[keyPath: set].formUnion(ids)
    }

    /// Ticked items of the view a sidebar selection shows.
    func count(for selection: SidebarSelection) -> Int {
        switch selection {
        case .all, .recent, .orphans, .category: return entries.count
        case .background: return background.count
        case .receipts: return packages.count
        case .leftovers: return leftovers.count
        case .quarantine: return quarantine.count
        case .overview, .apps, .watch, .queue, .history: return 0
        }
    }

    /// Clears the ticks of the view a sidebar selection shows.
    func clear(for selection: SidebarSelection) {
        switch selection {
        case .all, .recent, .orphans, .category: entries.removeAll()
        case .background: background.removeAll()
        case .receipts: packages.removeAll()
        case .leftovers: leftovers.removeAll()
        case .quarantine: quarantine.removeAll()
        case .overview, .apps, .watch, .queue, .history: break
        }
    }
}

/// A checkbox bound to membership in a set of marks.
///
/// Gets `Marks` passed in instead of reading the environment: it lives in
/// table and list cells, which AppKit hosts one by one — a cell laid out
/// without the environment crashed the app (live 2026-09-27, 0.2.0 build 34).
struct MarkBox: View {
    let id: String
    let set: ReferenceWritableKeyPath<Marks, Set<String>>
    let marks: Marks
    /// The queue, to show what this row already has there (TJ, 2026-09-27).
    let queue: QueueModel
    /// The queue targets this row stands for (a background row: its components).
    let targets: [QueueTarget]

    var body: some View {
        let queued = targets.compactMap { queue.item(for: $0) }
        if queued.isEmpty {
            checkbox
        } else if queued.count < targets.count {
            // Partly queued (a background row whose components are queued one by one):
            // the rest can still be ticked; the badge says how much is queued.
            HStack(spacing: 2) {
                checkbox
                Text("\(queued.count)/\(targets.count)").font(.caption2).foregroundStyle(Self.color(for: queued))
                    .help(String(localized: "In der Warteschlange: \(queued.map(\.action.title).joined(separator: ", "))"))
            }
        } else {
            // Already in the queue: shown instead of the checkbox; a click takes it out again.
            Button { queue.remove(Set(queued.map(\.id))) } label: {
                Image(systemName: "tray.full.fill").foregroundStyle(Self.color(for: queued))
            }
            .buttonStyle(.borderless)
            .disabled(queue.phase != .idle)
            .help(queue.phase == .idle
                ? String(localized: "In der Warteschlange: \(queued.map(\.action.title).joined(separator: ", ")) — klicken zum Herausnehmen")
                : String(localized: "In der Warteschlange: \(queued.map(\.action.title).joined(separator: ", "))"))
        }
    }

    /// Blue while open, green when done, orange when refused or failed.
    static func color(for items: [QueueItem]) -> Color {
        if items.contains(where: { if case .failed = $0.status { return true }; if case .refused = $0.status { return true }; return false }) {
            return .orange
        }
        return items.allSatisfy(\.isFinished) ? .green : .blue
    }

    private var checkbox: some View {
        Toggle("", isOn: Binding(
            get: { marks[keyPath: set].contains(id) },
            set: { on in if on { marks[keyPath: set].insert(id) } else { marks[keyPath: set].remove(id) } }))
            .toggleStyle(.checkbox)
            .labelsHidden()
            .help("Für die Stapelverarbeitung markieren")
    }
}

/// In a detail column: "in the queue: …" with a way to take it out again.
struct QueuedBanner: View {
    let targets: [QueueTarget]
    @Environment(QueueModel.self) private var queue

    var body: some View {
        let queued = targets.compactMap { queue.item(for: $0) }
        if !queued.isEmpty {
            Section {
                HStack {
                    Label { Text("In der Warteschlange: \(queued.map(\.action.title).joined(separator: ", "))") } icon: {
                        Image(systemName: "tray.full.fill").foregroundStyle(MarkBox.color(for: queued))
                    }
                    Spacer()
                    Button("Herausnehmen") { queue.remove(Set(queued.map(\.id))) }
                        .help("Herausnehmen — nimmt diesen Eintrag wieder aus der Warteschlange. Es wird nichts ausgeführt.")
                        .disabled(queue.phase != .idle)
                }
            }
        }
    }
}

// MARK: - Options per target

/// Which actions a queue target can take — from the same next steps the
/// detail view offers (one gate, one matrix).
@MainActor
enum QueueOptions {
    /// The actions for a target, in the order the detail view lists them.
    static func actions(for target: QueueTarget, store: InventoryStore) -> [ActionRequest] {
        switch target {
        case .entry(let key):
            guard let row = store.row(for: key) else { return [] }
            return EntrySummary.build(for: row.item).nextSteps.compactMap(\.action)
        default:
            return target.defaultActions
        }
    }

    /// Queue items for ticked inventory entries, grouped by action: every
    /// entry that offers the action is in its group.
    /// Entries without an automatic action come back as by-hand items
    /// (step 4) — except Apple's own, which nobody should change.
    static func entryGroups(keys: Set<String>, store: InventoryStore, origin: String)
        -> (groups: [(title: String, items: [QueueItem])], none: [QueueItem]) {
        var groups: [String: (title: String, items: [QueueItem])] = [:]
        var order: [String] = []
        var none: [QueueItem] = []
        for key in keys.sorted() {
            guard let row = store.row(for: key) else { continue }
            let actions = actions(for: .entry(key: key), store: store)
            // Controllable entries (e.g. disabled ones, whose only action is
            // "disable") are not "by hand" — the switch is ours (review C6).
            if actions.isEmpty && !row.isAppleInternal && (row.item.control?.actions.isEmpty ?? true) {
                none.append(QueueItem(target: .entry(key: key), title: row.name, origin: origin,
                                      action: .manual(key: key), manualBaseline: row.item.enabled))
            }
            for action in actions {
                guard case .remediation(let operation, _) = action else { continue }
                if groups[operation] == nil { groups[operation] = (action.title, []); order.append(operation) }
                groups[operation]?.items.append(QueueItem(target: .entry(key: key), title: row.name, origin: origin, action: action))
            }
        }
        return (order.compactMap { groups[$0] }, none)
    }
}

// MARK: - Batch panel (detail column while items are ticked)

/// The detail column while items are ticked: how many, which actions are
/// possible for how many of them, and "add to the queue".
struct BatchPanel: View {
    @Environment(QuarantineModel.self) private var quarantine
    let selection: SidebarSelection
    @Environment(Marks.self) private var marks
    @Environment(InventoryStore.self) private var store
    @Environment(QueueModel.self) private var queue
    @Environment(LeftoversModel.self) private var leftovers
    @State private var added: Int?

    var body: some View {
        Form {
            Section {
                Text("\(marks.count(for: selection)) markiert").font(.title3).bold()
                Text("Wähle, was mit ihnen geschehen soll. Die Aktionen landen zuerst in der Warteschlange — ausgeführt wird erst dort, nach einem gemeinsamen Plan.")
                    .foregroundStyle(.secondary)
            }
            Section("Zur Warteschlange hinzufügen") {
                switch selection {
                case .all, .recent, .orphans, .category, .background:
                    entryButtons(keys: entryKeys, origin: originName)
                case .receipts:
                    addButton(title: String(localized: "Paket deinstallieren"),
                              items: marks.packages.sorted().map {
                                  QueueItem(target: .package(id: $0), title: $0, origin: originName, action: .uninstall(package: $0))
                              }, of: marks.packages.count)
                case .leftovers:
                    addButton(title: String(localized: "Reste in die Quarantäne verschieben"),
                              items: marks.leftovers.sorted().map {
                                  QueueItem(target: .leftovers(bundleID: $0), title: $0, origin: originName, action: .leftovers(bundleID: $0))
                              }, of: marks.leftovers.count)
                case .quarantine:
                    // Only what still has a tick box: a tick outlives its row
                    // when the entry was restored meanwhile (review S5).
                    let ticked = quarantine.entries.filter { marks.quarantine.contains($0.name) && quarantine.isMarkable($0) }
                        .sorted { $0.name < $1.name }
                    addButton(title: String(localized: "Aus der Quarantäne wiederherstellen"),
                              // An update's entry goes back by a swap (its own
                              // button in the detail), not by a plain move.
                              // Entries of the user's quarantine that came
                              // from outside the home go back as root only.
                              items: ticked.filter { $0.kind != "update" && quarantine.isRestorableInApp($0) }.map {
                                  QueueItem(target: .quarantine(name: $0.name), title: $0.name, origin: originName,
                                            action: .restore(quarantine: $0.name))
                              }, of: marks.quarantine.count)
                    // Only entries the app can delete: the rest (root-owned
                    // files in the user's quarantine) is the Terminal's.
                    addButton(title: String(localized: "Endgültig löschen"),
                              items: ticked.filter { !quarantine.needsTerminal.contains($0.name) }
                                  .map {
                                      QueueItem(target: .quarantine(name: $0.name), title: $0.name, origin: originName,
                                                action: .purge(quarantine: $0.name, system: quarantine.isSystemEntry($0)))
                                  }, of: marks.quarantine.count)
                    Text("Endgültig löschen hat keinen Rückweg. Die Warteschlange fragt vor dem Ausführen noch einmal nach.")
                        .font(.caption).foregroundStyle(.secondary)
                    Text("Nicht jede Aktion passt zu jedem Eintrag: Was von außerhalb deines Benutzerordners kam, stellt nur das Terminal wieder her; ein Update geht über „Alte Version zurückholen…“ zurück; was nur root löschen darf, löscht nur das Terminal. Die Detailspalte des Eintrags nennt den Weg.")
                        .font(.caption).foregroundStyle(.secondary)
                case .overview, .apps, .watch, .queue, .history:
                    EmptyView()
                }
            }
            if let added {
                Section {
                    Label("\(added) zur Warteschlange hinzugefügt", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    Button("Warteschlange öffnen") { store.selection = .queue }
                        .help("Warteschlange öffnen — zeigt alle gesammelten Aktionen, dort prüfen und ausführen.")
                }
            }
            Section {
                Button("Markierung aufheben") { marks.clear(for: selection) }
                    .help("Markierung aufheben — entfernt die Häkchen in dieser Ansicht. Einträge, die schon in der Warteschlange stehen, bleiben dort.")
            }
        }
        .formStyle(.grouped)
        .onChange(of: marks.count(for: selection)) { _, _ in added = nil }
    }

    /// Inventory keys behind the ticks (background rows stand for their components).
    private var entryKeys: Set<String> {
        guard selection == .background else { return marks.entries }
        guard let view = store.background else { return [] }
        let byID = store.itemsByDisplayID
        let entries = BackgroundEntry.entries(from: view, items: byID).filter { marks.background.contains($0.id) }
        return Set(entries.flatMap { $0.row.components.compactMap { byID[$0.id]?.key } })
    }

    /// The name of the current view, stored with each queue item.
    private var originName: String {
        switch selection {
        case .overview: return String(localized: "Übersicht")
        case .all: return String(localized: "Alle Einträge")
        case .recent: return String(localized: "Neu seit letztem Blick")
        case .orphans: return String(localized: "Verwaist")
        case .category(let category): return category.localizedTitle
        case .background: return String(localized: "Hintergrund")
        case .receipts: return String(localized: "Pakete")
        case .leftovers: return String(localized: "App-Reste")
        case .apps: return String(localized: "Apps")
        case .quarantine: return String(localized: "Quarantäne")
        case .watch: return String(localized: "Beobachtung")
        case .queue: return String(localized: "Warteschlange")
        case .history: return String(localized: "Verlauf")
        }
    }

    /// One button per action the ticked entries offer, with "n of m".
    @ViewBuilder private func entryButtons(keys: Set<String>, origin: String) -> some View {
        let (groups, none) = QueueOptions.entryGroups(keys: keys, store: store, origin: origin)
        if groups.isEmpty {
            Text("Für keinen der markierten Einträge gibt es eine automatische Aktion.").foregroundStyle(.secondary)
        }
        ForEach(groups, id: \.title) { group in
            addButton(title: group.title, items: group.items, of: keys.count)
        }
        if !none.isEmpty {
            DisclosureGroup("\(none.count) ohne automatische Aktion") {
                ForEach(none) { Text($0.title).font(.callout) }
                Text("Deren Schalter verwaltet macOS selbst. In der Warteschlange steht unter „Von Hand“, wo es geht; „Jetzt prüfen“ dort hakt ab, was erledigt ist.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            addButton(title: String(localized: "Als „Von Hand“ in die Warteschlange"), items: none, of: keys.count)
        }
    }

    /// "Title — n of m" that adds the items and clears the ticks it used.
    private func addButton(title: String, items: [QueueItem], of total: Int) -> some View {
        Button {
            added = queue.add(items)
            marks.clear(for: selection)
            // Queued entries lose their ticks everywhere (e.g. added from the
            // background view while also ticked in the inventory) — review S3.
            for item in items { if case .entry(let key) = item.target { marks.entries.remove(key) } }
        } label: {
            HStack {
                Text(title)
                Spacer()
                Text("\(items.count) von \(total)").foregroundStyle(.secondary)
            }
        }
        .help(String(localized: "\(title) — legt \(items.count) von \(total) markierten Einträgen in die Warteschlange (nur die, zu denen diese Aktion passt). Ausgeführt wird erst dort."))
        .disabled(items.isEmpty || queue.phase != .idle)
    }
}

/// Toolbar button "Alle ankreuzen": ticks every row the view shows right
/// now that can be ticked (TJ 2026-12-16). The batch panel in the right
/// column then offers what fits the ticked rows.
struct TickAllButton: View {
    /// The tickable rows as shown — filtered, searched, not yet in the queue.
    let ids: [String]
    /// The view's set of ticks.
    let set: ReferenceWritableKeyPath<Marks, Set<String>>
    /// Passed in, like for `MarkBox`: toolbar content reads no environment of its own.
    let marks: Marks

    var body: some View {
        let open = ids.filter { !marks[keyPath: set].contains($0) }
        Button { marks.tick(open, in: set) } label: {
            Label("Alle ankreuzen (\(open.count))", systemImage: "checklist.checked")
        }
        .keyboardShortcut("a", modifiers: [.command, .shift])
        .disabled(open.isEmpty)
        .help("Alle ankreuzen (⇧⌘A) — setzt das Häkchen bei allen Zeilen, die diese Ansicht gerade zeigt. Rechts stehen dann die Aktionen, die zu ihnen passen; ausgeführt wird erst in der Warteschlange.")
    }
}

// MARK: - The queue

/// The work queue: every queued action with its switchable choice, the
/// shared plan, the run with progress, and the way back.
struct QueuePane: View {
    @Environment(QueueModel.self) private var queue
    @Environment(InventoryStore.self) private var store
    @Environment(HelperStatus.self) private var helper
    @Environment(WatchModel.self) private var watch
    @Environment(QuarantineModel.self) private var quarantine
    @Environment(LeftoversModel.self) private var leftovers
    @Binding var selection: QueueItem.ID?
    @State private var confirmClear = false
    /// The items that delete for good, as shown in the question before the
    /// run (Return on "Alle ausführen" must never delete unasked). The run
    /// gets exactly these ids; the model refuses any other irreversible item.
    @State private var confirmIrreversible: [QueueItem]?

    var body: some View {
        VStack(spacing: 0) {
            PaneIntro(text: "Gesammelte Aktionen aus allen Ansichten. „Plan prüfen“ rechnet alle auf einmal durch; „Alle ausführen“ fragt für alle Schritte mit Administratorrechten nur einmal nach Touch ID. Ein Fehler hält die übrigen nicht an. Reihenfolge: zuerst alle Schritte mit Administratorrechten, dann die übrigen; Entfernen und Deaktivieren vor Wiederherstellen und Deinstallieren.")
                .padding(12)
            if let notice = queue.loadNotice {
                HStack(alignment: .firstTextBaseline) {
                    Label(notice, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                    Spacer()
                    Button("OK") { queue.loadNotice = nil }
                }
                .font(.callout).padding(.horizontal, 12).padding(.bottom, 8)
            }
            if queue.items.isEmpty {
                ContentUnavailableView("Warteschlange ist leer", systemImage: "tray",
                                       description: Text("Markiere in einer Ansicht Einträge und füge sie rechts hinzu."))
            } else {
                let conflicts = queue.conflicts { store.row(for: $0)?.item.provenance?.packageIdentifier }
                let automatic = queue.items.filter { !$0.isManual }
                let open = automatic.filter { !$0.isFinished }
                let problems = automatic.filter(\.isProblem)
                let done = automatic.filter { $0.status == .done }
                let manual = queue.items.filter(\.isManual)
                List(selection: $selection) {
                    // Open, failed and done apart: a failed item is no open task,
                    // and it needs a cause, not another click on "run" (TJ 2026-11-01).
                    if !open.isEmpty {
                        Section("Offen") {
                            ForEach(open) { item in
                                QueueRow(item: item, conflict: conflicts[item.id], queue: queue, store: store).tag(item.id)
                            }
                        }
                    }
                    if !problems.isEmpty {
                        Section {
                            ForEach(problems) { item in
                                QueueRow(item: item, conflict: conflicts[item.id], queue: queue, store: store).tag(item.id)
                            }
                        } header: {
                            Text("Fehlgeschlagen oder abgelehnt")
                        } footer: {
                            problemsFooter(problems)
                        }
                    }
                    if !done.isEmpty {
                        Section("Erledigt") {
                            ForEach(done) { item in
                                QueueRow(item: item, conflict: conflicts[item.id], queue: queue, store: store).tag(item.id)
                            }
                        }
                    }
                    if !manual.isEmpty {
                        Section {
                            ForEach(manual) { item in QueueManualRow(item: item, queue: queue, store: store).tag(item.id) }
                        } header: {
                            Text("Von Hand")
                        } footer: {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Das erledigst du selbst an der genannten Stelle. „Jetzt prüfen“ liest alles frisch ein — auch die Schalter der Systemeinstellungen, die ⌘R aus dem Zwischenspeicher nimmt — und hakt ab, was verschwunden oder ausgeschaltet ist.")
                                    .font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button("Jetzt prüfen") { Task { await store.refresh(reuseBTM: false, reason: .user) } }
                                    .help("Jetzt prüfen — liest das Inventar frisch ein (ohne Zwischenspeicher) und hakt ab, was sich inzwischen erledigt hat. Netzwerkdienste hakst du selbst ab.")
                                    .disabled(store.isScanning)
                            }
                        }
                    }
                }
            }
            Divider()
            footer.padding(12)
        }
        .onAppear {
            updatePrivileged()
            tickOffManual()
        }
        // Every finished scan may show by-hand items done.
        .onChange(of: store.lastScan) { _, _ in tickOffManual() }
        .onChange(of: helper.isReady) { _, _ in updatePrivileged() }
        .onChange(of: helper.version) { _, _ in updatePrivileged() }
        .confirmationDialog(confirmIrreversible?.count == 1 ? String(localized: "1 Auftrag löscht endgültig")
                                                            : String(localized: "Mehrere Aufträge löschen endgültig"),
                            isPresented: Binding(get: { confirmIrreversible != nil }, set: { if !$0 { confirmIrreversible = nil } }),
                            presenting: confirmIrreversible) { final in
            Button("Alle ausführen", role: .destructive) { Task { await run(confirmed: Set(final.map(\.id))) } }
        } message: { final in
            Text(Self.irreversibleQuestion(final))
        }
        .confirmationDialog("Warteschlange leeren?", isPresented: $confirmClear) {
            Button("Leeren — nichts wird ausgeführt", role: .destructive) { queue.clear() }
        }
    }

    /// Under the failed items: the common cause in words, and what to do.
    @ViewBuilder private func problemsFooter(_ problems: [QueueItem]) -> some View {
        let hints = problems.compactMap(QueueFailureHint.explain)
        let needsAccess = hints.contains { $0.settingsURL != nil }
        VStack(alignment: .leading, spacing: 6) {
            Text(needsAccess
                 ? "Diese Einträge sind nicht oder nicht ganz ausgeführt. Meist verweigert macOS den Zugriff auf die Daten anderer Apps: Gib LaunchKeeper den Festplattenvollzugriff, starte LaunchKeeper neu und klicke dann „Erneut versuchen“. Den Grund je Eintrag zeigt ein Klick auf die Zeile."
                 : "Diese Einträge sind nicht oder nicht ganz ausgeführt. Den Grund je Eintrag zeigt ein Klick auf die Zeile; was sich nicht beheben lässt, nimmst du aus der Liste.")
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                if needsAccess, let url = URL(string: QueueFailureHint.fullDiskAccessURL) {
                    Button("Festplattenvollzugriff öffnen") { NSWorkspace.shared.open(url) }
                        .help("Öffnet Systemeinstellungen › Datenschutz & Sicherheit › Festplattenvollzugriff. Dort LaunchKeeper einschalten (oder mit + hinzufügen).")
                }
                Button("Erneut versuchen") { queue.retryProblems() }
                    .help("Erneut versuchen — setzt die fehlgeschlagenen und abgelehnten Einträge zurück auf offen; „Alle ausführen“ versucht sie dann noch einmal.")
                Button("Aus der Liste nehmen") { queue.clearProblems() }
                    .help("Aus der Liste nehmen — entfernt die fehlgeschlagenen und abgelehnten Einträge. Nichts wird ausgeführt.")
            }
            .disabled(queue.phase != .idle)
        }
        .padding(.top, 4)
    }

    /// Controls and progress under the list.
    @ViewBuilder private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch queue.phase {
            case .planning:
                HStack { ProgressView().controlSize(.small); Text("Plan wird für alle Einträge berechnet …").foregroundStyle(.secondary) }
            case .running(let done, let total):
                ProgressView(value: Double(done), total: Double(max(total, 1))) {
                    Text("\(done) von \(total) erledigt")
                }
            case .idle:
                summary
            }
            // One row when the column is wide enough, else housekeeping and
            // run controls on two rows — never truncated labels (TJ 2026-09-28).
            ViewThatFits(in: .horizontal) {
                HStack { housekeeping; Spacer(); runControls }
                VStack(alignment: .leading, spacing: 6) {
                    HStack { housekeeping }
                    HStack { Spacer(); runControls }
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack { clearButtons }
                    HStack { undoButton }
                    HStack { Spacer(); runControls }
                }
            }
        }
    }

    /// Emptying the queue, removing what is done, adding the ways back.
    @ViewBuilder private var housekeeping: some View {
        clearButtons
        undoButton
    }

    /// "Leeren" and "Erledigte entfernen".
    @ViewBuilder private var clearButtons: some View {
        Button("Leeren") { confirmClear = true }
            .help("Leeren — nimmt alle Einträge aus der Warteschlange (mit Rückfrage). Ausgeführtes bleibt ausgeführt.")
            .disabled(queue.items.isEmpty || queue.phase != .idle)
            .fixedSize()
        Button("Erledigte entfernen") { queue.clearDone() }
            .help("Erledigte entfernen — nimmt alle erfolgreich ausgeführten und abgehakten Einträge aus der Liste; offene, abgelehnte und fehlgeschlagene bleiben.")
            .disabled(!queue.items.contains { $0.status == .done || $0.status == .manual(done: true) } || queue.phase != .idle)
            .fixedSize()
    }

    /// "Rückwege hinzufügen" when the last run left ways back.
    @ViewBuilder private var undoButton: some View {
        let back = queue.undoItems()
        if !back.isEmpty && queue.phase == .idle {
            Button("Rückwege hinzufügen (\(back.count))") { queue.add(back) }
                .help("Rückwege hinzufügen — legt für jede in dieser Sitzung erledigte Aktion den Rückweg in die Warteschlange: Aktivieren ↔ Deaktivieren, Wiederherstellen aus der Quarantäne.")
                .fixedSize()
        }
    }

    /// Plan, run, stop.
    @ViewBuilder private var runControls: some View {
        if case .running = queue.phase {
            Button("Anhalten") { queue.stop() }
                .help("Anhalten — hält nach dem laufenden Eintrag an; halbe Sachen gibt es nicht.")
                .fixedSize()
        } else {
            Button("Plan prüfen") { Task { await queue.plan() } }
                .help("Plan prüfen — rechnet für alle offenen Einträge in einem Durchgang durch, was geschehen würde, ohne etwas zu ändern. Zeigt, welche Schritte Administratorrechte brauchen und was abgelehnt würde.")
                .disabled(!queue.items.contains { $0.status != .done && !$0.isManual } || queue.phase != .idle)
                .fixedSize()
            Button(needsTouchID ? "Alle ausführen (Touch ID)" : "Alle ausführen") {
                let final = queue.irreversibleOpen
                if final.isEmpty { Task { await run() } } else { confirmIrreversible = final }
            }
                .keyboardShortcut(.defaultAction)
                .help("Alle ausführen — führt alle offenen automatischen Einträge aus. Schritte mit Administratorrechten zuerst, zusammen mit nur einer Touch-ID-Abfrage; ein Fehler hält die übrigen nicht an.")
                .disabled(!queue.items.contains { !$0.isFinished && !$0.isManual } || queue.phase != .idle)
                .fixedSize()
        }
    }

    /// Counts by status, one line.
    private var summary: some View {
        let open = queue.items.filter { !$0.isFinished }.count
        let done = queue.items.filter { $0.status == .done || $0.status == .manual(done: true) }.count
        let problems = queue.items.filter { if case .failed = $0.status { return true }; if case .refused = $0.status { return true }; return false }.count
        return Text("\(queue.items.count) Einträge · \(open) offen · \(done) erledigt · \(problems) abgelehnt oder fehlgeschlagen")
            .font(.callout).foregroundStyle(.secondary)
    }

    /// Whether the run will ask for Touch ID (a checked plan with admin steps).
    private var needsTouchID: Bool {
        queue.items.contains { $0.status == .planned(needsAdmin: true) }
    }

    /// Ticks off by-hand items the current inventory shows as done.
    private func tickOffManual() {
        guard !store.rows.isEmpty, !store.isScanning else { return }
        queue.updateManual(complete: store.incompleteLayers.isEmpty) { key in store.row(for: key).map { $0.item.enabled } }
    }

    /// The helper takes administrator batches only when set up and current.
    private func updatePrivileged() {
        let usable = helper.isReady && !helper.isOutdated
        queue.privileged = usable
            ? RecordingBatchPerformer(PrivilegedBatchPerformer(), store: HistoryStore(tool: "helper")) : nil
        queue.stopPrivileged = usable ? { HelperClient.stopBatch() } : nil
    }

    /// What the question before a run with irreversible items says: the
    /// quarantine entries by the name in the action — that is what gets
    /// deleted, whatever title the stored queue shows (review 2026-12-16, S6).
    static func irreversibleQuestion(_ items: [QueueItem]) -> String {
        let names = items.compactMap { item -> String? in
            if case .purge(let name, _) = item.action { return QuarantineDetail.shortName(name) }
            return item.title
        }
        let shown = names.prefix(8).joined(separator: ", ")
        let list = names.count > 8 ? String(localized: "\(shown) und \(names.count - 8) weitere") : shown
        return String(localized: "Endgültig aus der Quarantäne gelöscht wird: \(list). Das lässt sich nicht wiederherstellen. Die übrigen Aufträge laufen wie gewohnt mit.")
    }

    /// Runs the queue as LaunchKeeper's own action (the watch labels its
    /// changes, no notifications), then reads the views again once.
    /// - Parameter confirmed: The irreversible items the user confirmed for this run.
    private func run(confirmed: Set<QueueItem.ID> = []) async {
        helper.refresh()
        updatePrivileged()
        watch.ownActionStarted()
        await queue.execute(confirmedIrreversible: confirmed)
        watch.ownActionFinished()   // also rescans the inventory (one scan for the whole run)
        quarantine.reload()
        await leftovers.reload()
    }
}

/// One queue row: title, origin, the action (switchable), the status.
/// Models are passed in — list cells get no environment reads (see `MarkBox`).
struct QueueRow: View {
    let item: QueueItem
    let conflict: String?
    let queue: QueueModel
    let store: InventoryStore

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            QueueStatusIcon(status: item.status)
            VStack(alignment: .leading, spacing: 2) {
                // The live name when the entry is known — the stored title is
                // only a fallback (the queue file is not trusted, review C3).
                Text(liveTitle).lineLimit(1)
                HStack(spacing: 6) {
                    Text(item.origin)
                    if let reason = statusText { Text("· \(reason)") }
                }
                .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                if let conflict { Text(conflict).font(.caption).foregroundStyle(.orange) }
            }
            Spacer()
            actionPicker.frame(maxWidth: 230)
            Button { queue.remove([item.id]) } label: { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.borderless).foregroundStyle(.secondary)
                .help("Aus der Warteschlange nehmen — nichts wird ausgeführt")
                .disabled(queue.phase != .idle)
        }
        .padding(.vertical, 2)
    }

    /// The chosen action and all others this target allows.
    @ViewBuilder private var actionPicker: some View {
        let options = QueueOptions.actions(for: item.target, store: store)
        let choices = options.contains(item.action) ? options : [item.action] + options
        Picker("", selection: Binding(get: { item.action }, set: { queue.setAction($0, for: item.id) })) {
            ForEach(choices, id: \.self) { Text($0.title).tag($0) }
        }
        .labelsHidden()
        .disabled(queue.phase != .idle || choices.count < 2)
    }

    /// The entry's current name from the inventory, else the queued title.
    private var liveTitle: String {
        if case .entry(let key) = item.target, let row = store.row(for: key) { return row.name }
        return item.title
    }

    /// Status in words, when there is something to say.
    private var statusText: String? {
        switch item.status {
        case .pending: return String(localized: "Plan noch nicht geprüft")
        case .planned(let admin): return admin ? String(localized: "bereit · Touch ID") : String(localized: "bereit")
        case .running: return String(localized: "läuft …")
        case .done: return String(localized: "erledigt und überprüft")
        case .failed(let detail):
            return String(localized: "fehlgeschlagen: \(QueueFailureHint.explain(item)?.short ?? detail)")
        case .refused(let reason):
            return String(localized: "abgelehnt: \(QueueFailureHint.explain(item)?.short ?? reason)")
        case .manual(let done): return done ? String(localized: "erledigt") : String(localized: "von Hand")
        }
    }
}

/// A by-hand row: the entry, what to do, where — and a tick.
/// Models are passed in — list cells read no environment (see `MarkBox`).
struct QueueManualRow: View {
    let item: QueueItem
    let queue: QueueModel
    let store: InventoryStore

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Toggle("", isOn: Binding(get: { item.status == .manual(done: true) },
                                     set: { queue.setManual(done: $0, for: item.id, enabledNow: entry?.enabled) }))
                .toggleStyle(.checkbox).labelsHidden()
                .help("Als erledigt abhaken")
            VStack(alignment: .leading, spacing: 2) {
                Text(title).lineLimit(1).strikethrough(item.status == .manual(done: true))
                if let guide {
                    Text(guide.text).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                } else if item.isListener {
                    Text("lauscht gerade nicht — vielleicht nur beendet; selbst abhaken").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("nicht mehr im Inventar").font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let guide, let url = guide.url, let link = URL(string: url) {
                Button(guide.linkTitle ?? String(localized: "Öffnen")) { NSWorkspace.shared.open(link) }
            }
            Button { queue.remove([item.id]) } label: { Image(systemName: "xmark.circle.fill") }
                .buttonStyle(.borderless).foregroundStyle(.secondary)
                .help("Aus der Warteschlange nehmen")
                .disabled(queue.phase != .idle)
        }
        .padding(.vertical, 2)
    }

    private var entry: BackgroundItem? {
        if case .entry(let key) = item.target { return store.row(for: key)?.item }
        return nil
    }
    private var title: String { entry.map { store.row(for: $0.key)?.name ?? item.title } ?? item.title }
    private var guide: ManualGuide? { entry.map(ManualGuide.for) }
}

/// The status as a coloured symbol.
struct QueueStatusIcon: View {
    let status: QueueItem.Status

    var body: some View {
        switch status {
        case .pending: Image(systemName: "circle").foregroundStyle(.secondary)
        case .planned(let admin): Image(systemName: admin ? "lock.circle" : "circle.inset.filled").foregroundStyle(.blue)
        case .running: ProgressView().controlSize(.small)
        case .done: Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed: Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
        case .refused: Image(systemName: "hand.raised.fill").foregroundStyle(.orange)
        case .manual(let done):
            Image(systemName: done ? "checkmark.circle.fill" : "hand.point.up.left").foregroundStyle(done ? .green : .purple)
        }
    }
}

/// Detail of one queue item: the plan or the result, with the way back —
/// or, by hand, what to do and where.
struct QueueItemDetail: View {
    let item: QueueItem
    @Environment(QueueModel.self) private var queue
    @Environment(InventoryStore.self) private var store
    @Environment(HistoryModel.self) private var history

    /// Why it failed or was refused, and what to do — also after a restart,
    /// when the run's outcome is no longer in memory (the status is).
    @ViewBuilder private var problemSection: some View {
        let hint = QueueFailureHint.explain(item)
        Section(item.status.isRefusal ? "Abgelehnt" : "Fehlgeschlagen") {
            if let hint {
                Text(hint.text)
            }
            if let reason = item.status.reason {
                LabeledContent("Meldung") { Text(reason).font(.caption.monospaced()).textSelection(.enabled) }
            }
            HStack {
                if let url = hint?.settingsURL.flatMap(URL.init(string:)) {
                    Button("Festplattenvollzugriff öffnen") { NSWorkspace.shared.open(url) }
                }
                if hint?.obsolete != true {
                    Button("Erneut versuchen") { queue.setPending(item.id) }
                        .disabled(queue.phase != .idle)
                }
                Button("Aus der Liste nehmen") { queue.remove([item.id]) }
                    .disabled(queue.phase != .idle)
            }
        }
    }

    /// What to do by hand, where, and the tick.
    @ViewBuilder private var manualSection: some View {
        Section("Von Hand") {
            if case .entry(let key) = item.target, let row = store.row(for: key) {
                let guide = ManualGuide.for(row.item)
                Text(guide.text)
                if let url = guide.url, let link = URL(string: url) {
                    Button(guide.linkTitle ?? String(localized: "Öffnen")) { NSWorkspace.shared.open(link) }
                }
                if let path = row.item.path ?? row.item.executable, path.hasPrefix("/") {
                    Button("Im Finder zeigen") { revealInFinder(path) }
                }
                if row.item.type == .systemExtension, row.item.metadata["sysext-host-app"]?.hasPrefix("/") == true {
                    Button("Im Inventar zeigen") { store.reveal(key: key) }
                        .help("Dort steht „Mit App entfernen“.")
                }
            } else if item.isListener {
                Text("Das Programm lauscht gerade nicht. Das kann auch nur heißen, dass es beendet ist — erst abhaken, wenn es auch nach dem nächsten Start nicht wieder lauscht.").foregroundStyle(.secondary)
            } else {
                Text("Der Eintrag ist nicht mehr im Inventar — damit ist er erledigt.").foregroundStyle(.secondary)
            }
            Toggle("Erledigt", isOn: Binding(get: { item.status == .manual(done: true) },
                                             set: { done in
                if case .entry(let key) = item.target {
                    queue.setManual(done: done, for: item.id, enabledNow: store.row(for: key)?.item.enabled)
                }
            }))
        }
    }

    var body: some View {
        Form {
            if item.isManual { manualSection }
            Section {
                Text(item.title).font(.title3).bold()
                LabeledContent("Aktion", value: item.action.title)
                LabeledContent("Aus der Ansicht", value: item.origin)
                LabeledContent("Befehl") { Text(item.action.cliCommand(apply: true)).font(.caption.monospaced()).textSelection(.enabled) }
            }
            if item.isProblem { problemSection }
            if let outcome = queue.outcomes[item.id] {
                Section(item.isFinished ? "Ergebnis" : "Plan") {
                    ForEach(outcome.steps) { step in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text("\(step.id + 1). \(step.description)")
                                if step.needsAdmin { Image(systemName: "lock.fill").font(.caption).foregroundStyle(.secondary) }
                            }
                            Text(step.command).font(.caption.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
                            if let text = PreflightText.describe(step.finding) {
                                Label(text, systemImage: step.finding.blocks ? "xmark.octagon.fill" : "exclamationmark.triangle.fill")
                                    .font(.callout).foregroundStyle(step.finding.blocks ? .red : .orange)
                            }
                        }
                    }
                    ForEach(Array(outcome.messages.enumerated()), id: \.offset) { _, message in
                        Text(message).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                    if let undo = outcome.undo {
                        LabeledContent("Rückweg") { Text(undo).textSelection(.enabled) }
                    }
                }
            } else if item.isFinished, !item.isManual, let record = history.latest(for: item) {
                // After a restart the run's steps are gone from memory — the
                // history still knows when it ran and how it ended (1.4).
                Section("Ergebnis laut Verlauf") {
                    LabeledContent("Ergebnis", value: HistoryText.outcome(record.outcome))
                    LabeledContent("Zeit", value: record.time.formatted(date: .abbreviated, time: .shortened))
                    LabeledContent("Ausgeführt von", value: HistoryText.tool(record.tool))
                    if let name = record.quarantine {
                        LabeledContent("Quarantäne-Eintrag") { Text(name).font(.caption.monospaced()).textSelection(.enabled) }
                    }
                    Button("Im Verlauf zeigen") {
                        history.show(record)
                        store.selection = .history
                    }
                }
            } else if !item.isManual {
                Text("„Plan prüfen“ zeigt, was geschehen würde.").foregroundStyle(.secondary)
            }
            if case .entry(let key) = item.target, store.row(for: key) != nil {
                Section { Button("Im Inventar zeigen") { store.reveal(key: key) } }
            }
        }
        .formStyle(.grouped)
        .onAppear { history.reload() }
    }
}
