//
//  ViewsPanes.swift
//  LaunchKeeper — the dedicated views beside the inventory table:
//  background (Login Items & Extensions), packages, app leftovers, quarantine.
//

import SwiftUI
import AppKit
import AppCore
import LaunchKeeperKit

/// The live presence sources for the app-leftover check.
///
/// LaunchServices and the running apps are AppKit APIs (`NSWorkspace`);
/// they are assembled here because AppCore deliberately does not link AppKit.
enum LivePresence {
    /// Builds the three sources the "app is gone" verdict needs: installed
    /// bundle ids (application folders, extensions, running apps),
    /// LaunchServices and Spotlight.
    /// - Returns: Sources for `AppLeftoverScanner.scan(sources:)`.
    static func sources() -> AppPresenceSources {
        let runner = SystemCommandRunner()
        var installed = SystemAppPresence.installedBundleIdentifiers(home: NSHomeDirectory())
        installed.formUnion(SystemAppPresence.extensionIdentifiers(runner: runner))
        installed.formUnion(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        return AppPresenceSources(
            installed: installed,
            launchServices: { id in NSWorkspace.shared.urlsForApplications(withBundleIdentifier: id).first?.path },
            spotlight: SystemAppPresence.spotlight(runner: runner))
    }
}

/// Selects a file in a Finder window.
/// - Parameter path: Absolute path of the file or folder.
func revealInFinder(_ path: String) {
    NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
}

// MARK: - Hintergrund (System Settings › Login Items & Extensions, rebuilt)

/// System Settings › General › Login Items & Extensions, rebuilt from the
/// inventory (CLI `launchkeeper background`): "Open at Login", then one row
/// per app or developer with the switch the pane shows and its components.
///
/// The switch is the components' Background Task Management bit — exactly
/// what System Settings shows. A launchd override is invisible there and is
/// marked separately (verified against the real pane, CLI V0.5.2).
struct BackgroundPane: View {
    @Environment(InventoryStore.self) private var store
    @Environment(Marks.self) private var marks
    @Environment(QueueModel.self) private var queue
    /// Selected row, by `BackgroundEntry.id` (unique — the BTM identifier is not).
    @Binding var selection: String?

    var body: some View {
        if let view = store.background {
            // Built once per render, not per row (review: O(rows × entries)).
            let byID = store.itemsByDisplayID
            let entries = BackgroundEntry.entries(from: view, items: byID)
            List(selection: $selection) {
                Section {
                    PaneIntro(text: "So sieht macOS die Hintergrundobjekte — dieselbe Liste wie in Systemeinstellungen › Allgemein › Anmeldeobjekte & Erweiterungen. Wähle eine Zeile, um zu sehen, was dahintersteckt, und springe zu den einzelnen Komponenten.")
                }
                Section("Beim Anmelden öffnen") {
                    if view.loginItems.isEmpty { Text("Keine").foregroundStyle(.secondary) }
                    ForEach(view.loginItems, id: \.identifier) { item in
                        Label(item.name, systemImage: "person.crop.circle.badge.checkmark")
                            .help(item.bundlePath ?? item.identifier)
                    }
                }
                Section("Im Hintergrund erlauben — Apps und Entwickler") {
                    ForEach(entries.filter { !$0.unnamed }) { entry in BackgroundEntryRow(entry: entry, marks: marks, queue: queue, targets: targets(entry, byID)).tag(entry.id) }
                }
                let unnamed = entries.filter(\.unnamed)
                if !unnamed.isEmpty {
                    Section {
                        ForEach(unnamed) { entry in BackgroundEntryRow(entry: entry, marks: marks, queue: queue, targets: targets(entry, byID)).tag(entry.id) }
                    } header: {
                        Text("Im Hintergrund erlauben — ohne Entwicklerangabe")
                    } footer: {
                        Text("Für diese Einträge kennt macOS keinen Entwickler — meist nicht signierte Werkzeuge oder Skripte. Die Systemeinstellung zeigt sie deshalb unter dem Namen des Programms, das sie startet; so können Namen wie „bash“ oder „arch“ mehrfach erscheinen. Die zweite Zeile nennt, was tatsächlich dahintersteckt.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            .toolbar {
                // Rows without components have no switch of ours; fully queued rows show the queue symbol.
                TickAllButton(ids: entries.filter { entry in
                    let all = targets(entry, byID)
                    return !entry.row.components.isEmpty && !all.allSatisfy { queue.item(for: $0) != nil }
                }.map(\.id), set: \.background, marks: marks)
            }
        } else {
            ContentUnavailableView("Noch nicht eingelesen", systemImage: "clock",
                                   description: Text("Die Ansicht entsteht aus dem Inventar — ⌘R."))
        }
    }

    /// The queue targets a background row stands for: its components' entries.
    private func targets(_ entry: BackgroundEntry, _ byID: [String: BackgroundItem]) -> [QueueTarget] {
        entry.row.components.compactMap { byID[$0.id].map { QueueTarget.entry(key: $0.key) } }
    }
}

/// One background row: the name System Settings shows, what tells it apart
/// (kind, components or the real identity of an unnamed entry), and the switch.
struct BackgroundEntryRow: View {
    let entry: BackgroundEntry
    /// Passed in — list cells read no environment (see `MarkBox`).
    let marks: Marks
    let queue: QueueModel
    /// The queue targets of the row's components.
    let targets: [QueueTarget]

    var body: some View {
        HStack {
            if !entry.row.components.isEmpty { MarkBox(id: entry.id, set: \.background, marks: marks, queue: queue, targets: targets) }
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.title)
                Text(entry.subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if entry.row.components.contains(where: \.launchdDisabled) {
                Image(systemName: "exclamationmark.circle").foregroundStyle(.orange)
                    .help("Mindestens eine Komponente ist per launchd deaktiviert — in der Systemeinstellung unsichtbar")
            }
            ToggleBadge(toggle: entry.row.toggle)
        }
    }
}

/// The state of a background row's switch as a coloured word.
struct ToggleBadge: View {
    let toggle: BackgroundView.Toggle

    var body: some View {
        switch toggle {
        case .on: Text("an").foregroundStyle(.green)
        case .off: Text("aus").foregroundStyle(.secondary)
        case .mixed: Text("gemischt").foregroundStyle(.orange)
        case .appLevel: Text("App").foregroundStyle(.blue)
        case .none: Text("–").foregroundStyle(.secondary)
        }
    }
}

// MARK: - Pakete (receipts)

/// Installer packages (receipts) behind the inventory: version, install
/// date, files listed vs. missing, and the entries attributed to each.
struct ReceiptsPane: View {
    @Environment(InventoryStore.self) private var store
    @Environment(Marks.self) private var marks
    @Environment(QueueModel.self) private var queue
    /// Selected package id.
    @Binding var selection: String?
    @State private var onlyMissing = false
    @State private var sortOrder = [KeyPathComparator(\ReceiptsView.Row.id)]

    var body: some View {
        if let view = store.receipts, view.indexed {
            let rows = view.rows.filter { !onlyMissing || $0.missingFiles > 0 }.sorted(using: sortOrder)
            VStack(spacing: 0) {
            PaneIntro(text: "Installationspakete (.pkg), die auf diesem Mac Spuren hinterlassen haben. Fehlen Dateien, wurde das Programm meist schon gelöscht — der Beleg bleibt trotzdem liegen. Wähle ein Paket, um es sauber zu entfernen.")
                .padding(12)
            Table(rows, selection: $selection, sortOrder: $sortOrder) {
                TableColumn("") { row in MarkBox(id: row.id, set: \.packages, marks: marks, queue: queue, targets: [.package(id: row.id)]) }.width(22)
                TableColumn("Paket", value: \.id) { row in Text(row.id).textSelection(.enabled) }
                    .width(min: 200, ideal: 300)
                TableColumn("Version") { row in Text(row.version ?? "–") }.width(min: 60, ideal: 90)
                TableColumn("Installiert") { row in Text(row.installedAt.map { String($0.prefix(10)) } ?? "–") }
                    .width(min: 80, ideal: 90)
                TableColumn("Dateien", value: \.fileCount) { row in Text("\(row.fileCount)") }.width(60)
                TableColumn("Fehlen", value: \.missingFiles) { row in
                    Text(row.missingFiles == 0 ? "–" : "\(row.missingFiles)")
                        .foregroundStyle(row.missingFiles == 0 ? Color.secondary : Color.orange)
                }.width(60)
                TableColumn("Einträge") { row in
                    Text(row.items.joined(separator: ", ")).lineLimit(1).foregroundStyle(.secondary)
                }
            }
            }
            .toolbar {
                TickAllButton(ids: rows.map(\.id).filter { queue.item(for: .package(id: $0)) == nil }, set: \.packages, marks: marks)
                Toggle(isOn: $onlyMissing) { Label("Nur mit fehlenden Dateien", systemImage: "questionmark.folder") }
                    .help("Nur mit fehlenden Dateien — zeigt nur Pakete, von deren Dateien etwas fehlt: meist Belege längst gelöschter Software.")
            }
        } else {
            ContentUnavailableView("Keine Paket-Belege", systemImage: "shippingbox",
                                   description: Text("pkgutil hat nicht geantwortet oder das Inventar ist noch nicht eingelesen."))
        }
    }
}

// MARK: - App-Reste

/// What gone apps left behind. Loaded on first appearance (about 30 s),
/// shows only apps that are provably gone unless "show all" is on.
struct LeftoversPane: View {
    @Environment(LeftoversModel.self) private var model
    @Environment(Marks.self) private var marks
    @Environment(QueueModel.self) private var queue
    /// Selected bundle id.
    @Binding var selection: String?

    var body: some View {
        @Bindable var model = model
        Group {
            if model.isLoading && model.candidates.isEmpty {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Prüfe, welche Apps wirklich weg sind — LaunchServices, Spotlight, App-Ordner …")
                        .foregroundStyle(.secondary)
                }
            } else if model.visible.isEmpty {
                ContentUnavailableView("Keine Reste gefunden", systemImage: "sparkles",
                                       description: Text("Nichts, dessen App nachweislich fehlt."))
            } else {
                List(selection: $selection) {
                    Section {
                        PaneIntro(text: "Einstellungen, Caches und Daten von Apps, die nicht mehr installiert sind. Angezeigt wird nur, was nachweislich zu einer gelöschten App gehört. Wähle einen Eintrag, um die Reste anzusehen und in die Quarantäne zu verschieben.")
                    }
                    ForEach(model.visible, id: \.bundleIdentifier) { candidate in
                        LeftoverRow(candidate: candidate, marks: marks, queue: queue).tag(candidate.bundleIdentifier)
                    }
                }
            }
        }
        .toolbar {
            // Only apps that are gone: with "show all" on, the list also holds
            // installed apps, which the engine would only refuse.
            TickAllButton(ids: model.visible.filter { $0.presence.label == "gone" }.map(\.bundleIdentifier)
                              .filter { queue.item(for: .leftovers(bundleID: $0)) == nil },
                          set: \.leftovers, marks: marks)
            Toggle(isOn: $model.showAll) { Label("Auch vorhandene/unklare zeigen", systemImage: "eye") }
                .help("Auch vorhandene/unklare zeigen — listet zusätzlich Reste, deren App noch installiert ist oder bei denen das Urteil unsicher ist.")
            Button { Task { await model.reload() } } label: { Label("Neu prüfen", systemImage: "arrow.clockwise") }
                .disabled(model.isLoading)
                .help("App-Reste neu prüfen — sucht nur die Reste gelöschter Apps erneut; das Inventar liest „Neu einlesen“ weiter links (⌘R).")
        }
        .task { if !model.loaded { await model.reload() } }
    }
}

/// One line per candidate: bundle id, size and verdict. The paths and the
/// reasons are in `LeftoverDetail`.
struct LeftoverRow: View {
    let candidate: AppLeftoverCandidate
    /// Passed in — list cells read no environment (see `MarkBox`).
    let marks: Marks
    let queue: QueueModel

    var body: some View {
        HStack {
            MarkBox(id: candidate.bundleIdentifier, set: \.leftovers, marks: marks, queue: queue,
                    targets: [.leftovers(bundleID: candidate.bundleIdentifier)])
            Text(candidate.bundleIdentifier)
            Spacer()
            Text(ByteCountFormatter.string(fromByteCount: Int64(candidate.totalBytes), countStyle: .file))
                .foregroundStyle(.secondary)
            Text(candidate.presence.label).font(.caption)
                .foregroundStyle(candidate.presence.label == "gone" ? .orange : .secondary)
        }
    }
}

// MARK: - Quarantäne

/// What cleanup moved away: one selectable row per entry, grouped by what
/// it holds right now; the paths, the way back and the one real deletion
/// are in the detail column (`QuarantineDetail`) — like every other view
/// (TJ 2026-11-01: rows had to be unfolded before anything could be done).
struct QuarantinePane: View {
    @Environment(QuarantineModel.self) private var model
    @Environment(Marks.self) private var marks
    @Environment(InventoryStore.self) private var store
    @Environment(QueueModel.self) private var queue
    /// Selected entry name.
    @Binding var selection: String?
    @State private var confirmRemoveEmpty = false
    @State private var removingEmpty = false
    /// What the last "remove empty entries" or "delete due entries" did, for one line under the intro.
    @State private var removalNote: String?
    /// What "Fällige löschen…" showed when it was clicked — the dialog asks
    /// about exactly this, and nothing beyond it is deleted afterwards.
    @State private var sweepPlan: SweepPlan?
    @State private var sweeping = false
    @Environment(HelperStatus.self) private var helper
    /// How many items the action bar or a row's menu just put into the queue.
    @State private var added: Int?

    /// The due entries as they stood when the dialog opened. The list, the
    /// threshold and the clock can all move while it is open (Settings, the
    /// Terminal, midnight): the confirmation covers this set and no other
    /// (review 2026-12-15, B1).
    struct SweepPlan: Identifiable {
        let id = UUID()
        /// What will be deleted, with the store of each entry.
        let targets: [QuarantineSweep.Target]
        /// Their size together, in words; `nil` while not measured.
        let size: String?
        /// Whether the helper can take the system's entries right now.
        let helperUsable: Bool
        /// Due entries of the system's quarantine that stay without a usable helper.
        let leftForHelper: Int
        /// Due entries only the Terminal can delete.
        let leftForTerminal: Int

        var systemCount: Int { targets.filter(\.system).count }
    }

    var body: some View {
        Group {
            if model.entries.isEmpty {
                ContentUnavailableView("Quarantäne ist leer", systemImage: "archivebox",
                                       description: Text("Was LaunchKeeper beim Aufräumen wegnimmt, landet hier — wiederherstellbar."))
            } else {
                let groups = grouped
                let actions = actions
                VStack(spacing: 0) {
                actionBar(actions)
                Divider()
                List(selection: $selection) {
                    Section {
                        PaneIntro(text: "Was LaunchKeeper weggenommen hat, mit dem Ort, von dem es kam. Wähle einen Eintrag: rechts stehen die Pfade, das Wiederherstellen und das endgültige Löschen.")
                        LabeledContent(model.entries.count == 1 ? String(localized: "1 Eintrag belegt")
                                                                : String(localized: "\(model.entries.count) Einträge belegen"),
                                       value: QuarantineText.size(model.totalSize(of: model.entries)))
                            .help("Der Platz, den die Quarantäne auf der Festplatte belegt — das, was endgültiges Löschen höchstens freigibt. „mind.“ heißt: ein Teil ließ sich nicht lesen.")
                        if let removalNote {
                            Text(removalNote).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                    if !groups.due.isEmpty {
                        Section {
                            ForEach(groups.due, id: \.name) { row($0, actions) }
                        } header: {
                            Text("Fällig — älter als \(model.suggestAfterDays) Tage (\(QuarantineText.size(model.totalSize(of: groups.due))))")
                        } footer: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Ein Vorschlag, mehr nicht: LaunchKeeper löscht nichts von selbst. „Fällige löschen…“ entfernt diese Einträge nach Rückfrage endgültig. Die Frist steht in den Einstellungen unter „Quarantäne“.")
                                let terminal = groups.due.filter { model.needsTerminal.contains($0.name) && !model.isSystemEntry($0) }.count
                                if terminal > 0 {
                                    Text("\(terminal) davon darf nur root löschen: Diese gehen einzeln im Terminal — „Endgültig löschen…“ in der Detailspalte nennt den Befehl.")
                                }
                            }
                            .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    section("In der Quarantäne", groups.held, actions)
                    section("Unvollständig — nur ein Teil kam an", groups.partial, actions)
                    if !groups.empty.isEmpty {
                        Section {
                            ForEach(groups.empty, id: \.name) { row($0, actions) }
                        } header: {
                            Text("Leer — nichts verschoben")
                        } footer: {
                            Text("Versuche, bei denen macOS schon den ersten Schritt verweigert hat. Sie enthalten keine Dateien; „Leere Einträge entfernen“ räumt sie weg.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    section("Wiederhergestellt", groups.restored, actions)
                }
                }
            }
        }
        // "n added" is about the last click only: gone with the next tick
        // and when the queue starts or ends a run.
        .onChange(of: marks.quarantine.count) { old, new in if new > old { added = nil } }
        .onChange(of: queue.phase) { _, _ in added = nil }
        .toolbar {
            Button { model.reload(); Task { await model.measure() } } label: { Label("Neu laden", systemImage: "arrow.clockwise") }
                .help("Quarantäne neu laden — liest die Einträge der Quarantäne erneut und misst ihre Größe, z. B. nach Änderungen im Terminal.")
        }
        .confirmationDialog(sweepPlan.map(Self.sweepTitle) ?? "",
                            isPresented: Binding(get: { sweepPlan != nil }, set: { if !$0 { sweepPlan = nil } }),
                            presenting: sweepPlan) { plan in
            Button("Endgültig löschen", role: .destructive) { Task { await sweepDue(plan) } }
        } message: { plan in
            Text(Self.sweepQuestion(plan))
        }
        .confirmationDialog("\(model.emptyOwnEntries.count) leere Einträge entfernen?", isPresented: $confirmRemoveEmpty) {
            Button("Leere Einträge entfernen", role: .destructive) { Task { await removeEmpty() } }
        } message: {
            Text("In diesen Einträgen liegt keine Datei — bei den Versuchen wurde nichts verschoben. Es geht nichts verloren, was sich wiederherstellen ließe.")
        }
        .onAppear { model.reload() }
        // Sizes are measured off the main actor, again whenever the list changes.
        // (name and status: a restore empties an entry without renaming it).
        .task(id: model.entries.map { $0.name + "|" + $0.status }) { await model.measure() }
        .onChange(of: queue.phase) { _, phase in if phase == .idle { Task { await model.measure() } } }
    }

    /// The view's name, stored with each queue item (as in `BatchPanel`).
    private var origin: String { String(localized: "Quarantäne") }

    /// What the action bar and every row's menu need, worked out once per
    /// pass over the body — a row's menu is built with the row, not on the
    /// click, so nothing in it may walk the whole list (review 2026-12-26, S1).
    struct Actions {
        /// The entries "Alle ankreuzen" would tick: with a tick box, not yet queued.
        let tickable: [String]
        /// How many of those have no tick yet.
        let open: Int
        /// The ticked entries that are not in the queue — a tick can outlive
        /// its box, and queueing again would silently swap the action.
        let ticked: Set<String>
        /// What "restore" and "delete for good" give for the ticked entries.
        let restore: [QueueItem]
        let purge: [QueueItem]
    }

    private var actions: Actions {
        let tickable = model.entries.filter { model.isMarkable($0) && queue.item(for: .quarantine(name: $0.name)) == nil }.map(\.name)
        let ticked = marks.quarantine.filter { queue.item(for: .quarantine(name: $0)) == nil }
        return Actions(tickable: tickable, open: tickable.filter { !marks.quarantine.contains($0) }.count, ticked: ticked,
                       restore: model.restoreItems(for: ticked, origin: origin),
                       purge: model.purgeItems(for: ticked, origin: origin))
    }

    /// Puts items into the queue and takes their ticks away. Ticks of
    /// entries the action did not fit stay, for the next action.
    private func enqueue(_ items: [QueueItem]) {
        guard queue.phase == .idle, !items.isEmpty else { return }
        added = queue.add(items)
        for item in items { if case .quarantine(let name) = item.target { marks.quarantine.remove(name) } }
    }

    /// The actions of this view, right above the list they act on (TJ
    /// 2026-12-26: the toolbar is too far from the rows). First line: what
    /// goes for the whole list. Second line, only with ticks: what goes for
    /// the ticked entries — the same lists as the batch panel on the right.
    @ViewBuilder private func actionBar(_ actions: Actions) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                TickAllButton(ids: actions.tickable, set: \.quarantine, marks: marks)
                Spacer()
                let due = model.sweepableEntries
                if !due.isEmpty {
                    Button { sweepPlan = makeSweepPlan() } label: {
                        Label("Fällige löschen… (\(due.count))", systemImage: "clock.badge.xmark")
                    }
                    .disabled(sweeping || removingEmpty || queue.phase != .idle)
                    .help("Fällige löschen — fragt erst nach und löscht dann die Einträge endgültig, die älter sind als die eingestellte Frist. Ohne Rückweg.")
                }
                let empty = model.emptyOwnEntries
                if !empty.isEmpty {
                    Button { confirmRemoveEmpty = true } label: {
                        Label("Leere Einträge entfernen (\(empty.count))", systemImage: "trash")
                    }
                    .disabled(removingEmpty || sweeping || queue.phase != .idle)
                    .help("Leere Einträge entfernen — löscht die Einträge deiner Quarantäne, in denen keine Datei liegt (gescheiterte Versuche). Einträge mit Dateien bleiben.")
                }
            }
            if !marks.quarantine.isEmpty {
                HStack(spacing: 8) {
                    Text("\(marks.quarantine.count) markiert").bold()
                    Button { enqueue(actions.restore) } label: {
                        Label("Wiederherstellen (\(actions.restore.count))", systemImage: "arrow.uturn.backward")
                    }
                    .disabled(actions.restore.isEmpty || queue.phase != .idle)
                    .help("Wiederherstellen — legt die markierten Einträge, die die App zurücklegen kann, in die Warteschlange. Ausgeführt wird erst dort.")
                    Button(role: .destructive) { enqueue(actions.purge) } label: {
                        Label("Endgültig löschen (\(actions.purge.count))", systemImage: "trash")
                    }
                    .disabled(actions.purge.isEmpty || queue.phase != .idle)
                    .help("Endgültig löschen — legt die markierten Einträge, die die App löschen kann, in die Warteschlange. Die Warteschlange fragt vor dem Ausführen noch einmal nach; danach gibt es keinen Rückweg.")
                    Spacer()
                    Button("Markierung aufheben") { marks.quarantine.removeAll(); added = nil }
                        .help("Markierung aufheben — entfernt die Häkchen in dieser Ansicht. Einträge, die schon in der Warteschlange stehen, bleiben dort.")
                }
            }
            if let added {
                HStack(spacing: 8) {
                    Label("\(added) zur Warteschlange hinzugefügt", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    Button("Warteschlange öffnen") { store.selection = .queue }
                        .help("Warteschlange öffnen — zeigt alle gesammelten Aktionen, dort prüfen und ausführen.")
                }
            }
        }
        .labelStyle(.titleAndIcon)
        .padding(.horizontal, 12).padding(.vertical, 8)
    }

    /// The menu of a row (right click): the same actions, where the pointer
    /// is. On a ticked row they stand for all ticked entries, as in the
    /// Finder; on any other row for that entry alone.
    @ViewBuilder private func rowMenu(_ entry: QuarantineManifest, _ actions: Actions) -> some View {
        let ticked = marks.quarantine.contains(entry.name)
        let queued = queue.item(for: .quarantine(name: entry.name))
        if let queued {
            Button("Aus der Warteschlange nehmen") { queue.remove([queued.id]) }.disabled(queue.phase != .idle)
        } else if model.isMarkable(entry) {
            Button(ticked ? "Häkchen entfernen" : "Ankreuzen") {
                if ticked { marks.quarantine.remove(entry.name) } else { marks.quarantine.insert(entry.name) }
            }
            let restore = ticked ? actions.restore : model.restoreItems(for: [entry.name], origin: origin)
            let purge = ticked ? actions.purge : model.purgeItems(for: [entry.name], origin: origin)
            Divider()
            if ticked && actions.ticked.count > 1 { Text("\(actions.ticked.count) markierte Einträge") }
            Button(restore.count > 1 ? String(localized: "Wiederherstellen (\(restore.count)) — in die Warteschlange")
                                     : String(localized: "Wiederherstellen — in die Warteschlange")) {
                enqueue(restore)
            }
            .disabled(restore.isEmpty || queue.phase != .idle)
            Button(purge.count > 1 ? String(localized: "Endgültig löschen (\(purge.count)) — in die Warteschlange")
                                   : String(localized: "Endgültig löschen — in die Warteschlange"), role: .destructive) {
                enqueue(purge)
            }
            .disabled(purge.isEmpty || queue.phase != .idle)
        }
        Divider()
        Button("Im Finder zeigen") { revealInFinder(model.directory(of: entry)) }
        Button("Alle ankreuzen (\(actions.open))") { marks.tick(actions.tickable, in: \.quarantine) }
            .disabled(actions.open == 0)
    }

    /// Fixes what the dialog is about: the entries the app can delete now.
    private func makeSweepPlan() -> SweepPlan? {
        helper.refresh()
        let helperUsable = helper.isReady && !helper.isOutdated
        let due = model.dueEntries
        let sweepable = model.sweepableEntries
        // Without a usable helper the system's entries are not even tried —
        // no Touch ID is announced that cannot come.
        let chosen = sweepable.filter { helperUsable || !model.isSystemEntry($0) }
        guard !chosen.isEmpty else {
            removalNote = String(localized: "Die fälligen Einträge liegen in der Quarantäne des Systems. Dafür muss das Hilfsprogramm eingerichtet und aktuell sein (Einstellungen › Hilfsprogramm).")
            return nil
        }
        return SweepPlan(targets: chosen.map { .init(name: $0.name, system: model.isSystemEntry($0)) },
                         size: model.totalSize(of: chosen).map { QuarantineText.size($0) },
                         helperUsable: helperUsable,
                         leftForHelper: sweepable.count - chosen.count,
                         leftForTerminal: due.count - sweepable.count)
    }

    /// "3 fällige Einträge endgültig löschen?"
    static func sweepTitle(_ plan: SweepPlan) -> String {
        plan.targets.count == 1 ? String(localized: "1 fälligen Eintrag endgültig löschen?")
                                : String(localized: "\(plan.targets.count) fällige Einträge endgültig löschen?")
    }

    /// What the confirmation says: how much goes at most, that it is final,
    /// what macOS will ask for — and what stays and why.
    static func sweepQuestion(_ plan: SweepPlan) -> String {
        var parts: [String] = []
        if let size = plan.size {
            parts.append(String(localized: "Das gibt bis zu \(size) frei."))
        }
        parts.append(String(localized: "Die Dateien sind danach weg — ohne Rückweg."))
        if plan.systemCount > 0 {
            parts.append(String(localized: "Für die Quarantäne des Systems (\(plan.systemCount)) fragt macOS einmal nach Touch ID oder Passwort."))
        }
        if plan.leftForHelper > 0 {
            parts.append(String(localized: "Nicht dabei (\(plan.leftForHelper)): Einträge in der Quarantäne des Systems — das Hilfsprogramm ist nicht eingerichtet oder nicht aktuell."))
        }
        if plan.leftForTerminal > 0 {
            parts.append(String(localized: "Nicht dabei (\(plan.leftForTerminal)): Einträge, die nur root löschen darf — die gehen einzeln im Terminal."))
        }
        return parts.joined(separator: " ")
    }

    /// Deletes the confirmed entries for good — each through the engine's
    /// purge (kit), the system's entries as one helper batch with one Touch ID.
    ///
    /// Only what the dialog showed AND is still due now is deleted: the set
    /// can shrink between the click and the confirmation (an entry restored
    /// or deleted meanwhile, a longer threshold), never grow.
    private func sweepDue(_ plan: SweepPlan) async {
        sweeping = true
        defer { sweeping = false }
        model.reload()
        let stillDue = Dictionary(model.sweepableEntries.map { ($0.name, model.isSystemEntry($0)) },
                                  uniquingKeysWith: { first, _ in first })
        let targets = plan.targets.filter { stillDue[$0.name] == $0.system }
        guard !targets.isEmpty else {
            removalNote = String(localized: "Nichts gelöscht — die Einträge sind inzwischen nicht mehr fällig oder nicht mehr da.")
            return
        }
        let sizes = Dictionary(uniqueKeysWithValues: targets.map { ($0.name, model.sizes[$0.name]) })
        let sweep = QuarantineSweep(local: Performer.make(store: store),
                                    privileged: plan.helperUsable ? Performer.purgeBatch() : nil)
        let result = await Task.detached(priority: .userInitiated) { sweep.run(targets) }.value
        model.reload()
        if let selected = selection, !model.entries.contains(where: { $0.name == selected }) { selection = nil }
        var freed: EntrySize? = .zero
        for name in result.deleted { freed = freed.flatMap { sum in sizes[name].flatMap { $0 }.map { sum + $0 } } }
        var lines: [String] = []
        if result.deleted.count == targets.count {
            let done = targets.count == 1 ? String(localized: "1 Eintrag endgültig gelöscht.")
                                          : String(localized: "\(targets.count) Einträge endgültig gelöscht.")
            lines.append(freed.map { done + " " + String(localized: "Bis zu \(QuarantineText.size($0)) frei.") } ?? done)
        } else {
            lines.append(String(localized: "\(result.deleted.count) von \(targets.count) Einträgen endgültig gelöscht."))
        }
        if targets.count < plan.targets.count {
            lines.append(String(localized: "\(plan.targets.count - targets.count) waren inzwischen nicht mehr fällig oder nicht mehr da und sind geblieben."))
        }
        if result.authorizationDenied {
            lines.append(String(localized: "Die Anmeldung wurde abgebrochen — die Einträge des Systems sind geblieben."))
        }
        // Every entry that stayed, with the engine's reason — and where a
        // deletion stopped halfway, where the rest lies (it is no longer listed).
        for problem in result.problems {
            lines.append(String(localized: "\(QuarantineDetail.shortName(problem.name)): \(problem.reason)"))
            lines += problem.notes
        }
        removalNote = lines.joined(separator: "\n")
        await model.measure()
    }

    /// The entries by what they hold, newest first within each group; what
    /// is due stands in its own group and in no other.
    private var grouped: (due: [QuarantineManifest], held: [QuarantineManifest], partial: [QuarantineManifest],
                          empty: [QuarantineManifest], restored: [QuarantineManifest]) {
        var result: (due: [QuarantineManifest], held: [QuarantineManifest], partial: [QuarantineManifest],
                     empty: [QuarantineManifest], restored: [QuarantineManifest]) = ([], [], [], [], [])
        for entry in model.entries {
            if model.isDue(entry) { result.due.append(entry); continue }
            switch model.holding(of: entry) {
            case .complete: result.held.append(entry)
            case .partial: result.partial.append(entry)
            case .empty: result.empty.append(entry)
            case .restored: result.restored.append(entry)
            }
        }
        return result
    }

    /// One titled section, left out when empty.
    @ViewBuilder private func section(_ title: LocalizedStringKey, _ entries: [QuarantineManifest],
                                      _ actions: Actions) -> some View {
        if !entries.isEmpty {
            Section(title) { ForEach(entries, id: \.name) { row($0, actions) } }
        }
    }

    private func row(_ entry: QuarantineManifest, _ actions: Actions) -> some View {
        QuarantineRow(entry: entry, holding: model.holding(of: entry), size: model.size(of: entry),
                      markable: model.isMarkable(entry), marks: marks, queue: queue)
            .tag(entry.name)
            .contentShape(Rectangle())
            .contextMenu { rowMenu(entry, actions) }
    }

    /// Purges every empty entry of the user's own quarantine — as the user
    /// (kit 0.13), one engine run per entry, each with its own audit line.
    private func removeEmpty() async {
        removingEmpty = true
        // The folder of each entry, checked again right before its removal —
        // the list may be minutes old by the time the dialog is confirmed.
        let candidates = model.emptyOwnEntries.map { ($0.name, model.directory(of: $0)) }
        let performer = Performer.make(store: store)
        let (removed, firstProblem) = await Task.detached(priority: .userInitiated) { () -> (Int, String?) in
            var removed = 0
            var problem: String?
            for (name, directory) in candidates {
                guard QuarantineModel.holdsNoFile(directory) else { continue }
                let outcome = performer.perform(.purge(quarantine: name, system: false), apply: true)
                if outcome.state == .done { removed += 1 } else if problem == nil {
                    switch outcome.state {
                    case .failed(let detail), .refused(let detail): problem = detail
                    default: break
                    }
                }
            }
            return (removed, problem)
        }.value
        model.reload()
        if let selected = selection, !model.entries.contains(where: { $0.name == selected }) { selection = nil }
        if removed == candidates.count {
            removalNote = String(localized: "\(removed) leere Einträge entfernt.")
        } else {
            removalNote = String(localized: "\(removed) von \(candidates.count) leeren Einträgen entfernt.")
                + (firstProblem.map { " " + $0 } ?? String(localized: " Die übrigen enthalten inzwischen Dateien und bleiben."))
        }
        removingEmpty = false
    }
}

/// One line per quarantine entry: what it was, what it holds, when.
/// Models are passed in — list cells read no environment (see `MarkBox`).
struct QuarantineRow: View {
    let entry: QuarantineManifest
    let holding: QuarantineModel.Holding
    /// What the entry takes up; `nil` while it is being measured.
    let size: EntrySize?
    let markable: Bool
    let marks: Marks
    let queue: QueueModel

    var body: some View {
        HStack {
            if markable {
                MarkBox(id: entry.name, set: \.quarantine, marks: marks, queue: queue, targets: [.quarantine(name: entry.name)])
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(QuarantineDetail.title(of: entry)).lineLimit(1)
                Text(QuarantineDetail.kindLabel(entry.kind)).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text(QuarantineDetail.holdingLabel(holding)).font(.caption)
                .foregroundStyle(holding == .complete ? .green : holding == .empty || holding == .restored ? .secondary : .orange)
            if holding != .empty && holding != .restored {
                Text(QuarantineText.size(size)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    .frame(minWidth: 64, alignment: .trailing)
            }
            Text(String(entry.createdAt.prefix(10))).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// Receipt rows already carry the package id as `id`.
extension ReceiptsView.Row: @retroactive Identifiable {}

// MARK: - Shared

/// The explanation at the top of a view: what it shows and what can be done there.
struct PaneIntro: View {
    let text: LocalizedStringKey

    var body: some View {
        Label { Text(text).font(.callout).foregroundStyle(.secondary) } icon: {
            Image(systemName: "info.circle").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Detail columns of the dedicated views

/// Detail of one installer package: what it is, how much is left, next steps.
struct PackageDetail: View {
    let row: ReceiptsView.Row

    var body: some View {
        Form {
            QueuedBanner(targets: [.package(id: row.id)])
            SummarySections(title: row.id, summary: PackageSummary.build(for: row))
            if !row.items.isEmpty {
                Section("Startet automatisch") {
                    ForEach(row.items, id: \.self) { Text($0) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Detail of one app's leftovers: verdict with reasons, every path, next steps.
struct LeftoverDetail: View {
    let candidate: AppLeftoverCandidate

    var body: some View {
        Form {
            QueuedBanner(targets: [.leftovers(bundleID: candidate.bundleIdentifier)])
            SummarySections(title: candidate.bundleIdentifier, summary: LeftoverSummary.build(for: candidate))
        }
        .formStyle(.grouped)
    }
}

/// Detail of one background row: the switch, its components and where to change it.
struct BackgroundDetail: View {
    let entry: BackgroundEntry
    private var row: BackgroundView.Row { entry.row }

    var body: some View {
        Form {
            SummarySections(title: entry.unnamed ? "\(row.name) — \(entry.row.components.first?.label ?? "")" : row.name,
                            summary: BackgroundSummary.build(for: entry))
            Section("Komponenten") {
                ForEach(row.components, id: \.id) { component in
                    HStack {
                        Image(systemName: component.enabled ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(component.enabled ? .green : .secondary)
                        VStack(alignment: .leading) {
                            Text(component.name)
                            Text(component.label ?? component.type).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if component.launchdDisabled { Text("launchd: aus").font(.caption).foregroundStyle(.orange) }
                        if component.running { Text("läuft").font(.caption).foregroundStyle(.green) }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Detail of one quarantine entry: what it holds, each path with its state,
/// the way back and the one real deletion.
struct QuarantineDetail: View {
    let entry: QuarantineManifest
    @Environment(QuarantineModel.self) private var model
    @Environment(InventoryStore.self) private var store
    @Environment(HelperStatus.self) private var helper
    @Environment(WatchModel.self) private var watch
    @Environment(QueueModel.self) private var queue
    /// The open restore or purge sheet.
    @State private var sheet: QuarantineSheet?
    /// The open "bring the old version back" sheet of an update's entry.
    @State private var undoing = false
    @Environment(UpdateInstallModel.self) private var installer

    var body: some View {
        let holding = model.holding(of: entry)
        let system = model.isSystemEntry(entry)
        Form {
            QueuedBanner(targets: [.quarantine(name: entry.name)])
            Section {
                Text(Self.title(of: entry)).font(.title3).bold()
                LabeledContent("Art", value: Self.kindLabel(entry.kind))
                LabeledContent("Zustand", value: Self.holdingLabel(holding))
                LabeledContent("Angelegt", value: String(entry.createdAt.prefix(16)).replacingOccurrences(of: "T", with: " ")
                               + (model.age(of: entry).map { " · " + QuarantineText.age($0) } ?? ""))
                LabeledContent("Größe", value: QuarantineText.size(model.size(of: entry)))
                    .help("Der Platz, den dieser Eintrag auf der Festplatte belegt. „mind.“ heißt: ein Teil ließ sich nicht lesen.")
                LabeledContent("Ablage", value: system ? String(localized: "Quarantäne des Systems (Hilfsprogramm)")
                                                       : String(localized: "deine Quarantäne"))
                Text(Self.holdingExplanation(holding)).font(.callout).foregroundStyle(.secondary)
                if model.isDue(entry) {
                    Label("Älter als \(model.suggestAfterDays) Tage — zum Löschen vorgeschlagen. Von selbst wird nichts gelöscht.",
                          systemImage: "clock").font(.callout).foregroundStyle(.orange)
                }
            }
            Section("Pfade") {
                ForEach(entry.moves, id: \.original) { move in
                    let here = QuarantineModel.exists(move.quarantined)
                    HStack(alignment: .firstTextBaseline) {
                        Image(systemName: here ? "archivebox.fill" : "minus.circle")
                            .foregroundStyle(here ? Color.accentColor : .secondary)
                            .help(here ? String(localized: "liegt in der Quarantäne") : String(localized: "nicht in der Quarantäne"))
                        Text(move.original).font(.callout).textSelection(.enabled)
                    }
                }
                if entry.forgot { Text("Paketbeleg vergessen — Kopie liegt in der Quarantäne").font(.caption) }
            }
            if entry.notes.count > 1 {
                Section("Begründung") {
                    ForEach(Array(entry.notes.dropFirst().enumerated()), id: \.offset) { _, note in
                        Text(note).font(.callout).foregroundStyle(.secondary)
                    }
                }
            }
            Section {
                if QuarantineModel.holdsSwappedVersion(entry) {
                    Text("Dieser Eintrag hält die neuere Version, die beim Zurückholen der alten ersetzt wurde. Zurücklegen lässt sie sich nicht — aktualisiere die App neu, wenn du sie wieder willst. Der Eintrag kann gelöscht werden.")
                        .font(.callout).foregroundStyle(.secondary)
                } else if Self.swapsBack(entry) {
                    // The old version of an updated app does not go back by a
                    // plain move — the new version lies at its place. The kit
                    // swaps the two after checking seal and maker again.
                    if holding != .empty && entry.status == "applied-ok" {
                        Button("Alte Version zurückholen…") { undoing = true }
                            .disabled(installer.isBusy)
                            .help("Alte Version zurückholen — zeigt erst den Plan. Die Version in der Quarantäne und die installierte tauschen die Plätze.")
                    } else {
                        Text("An ihrem Platz liegt eine App, und dieser Eintrag ist nicht als vollständig vermerkt — LaunchKeeper tauscht hier nichts. „Im Finder zeigen“ führt zur alten Version; lege sie selbst zurück, wenn du sie brauchst.")
                            .font(.callout).foregroundStyle(.secondary)
                    }
                } else if Self.terminalOnly(entry, system: system) {
                    // The helper restores only entries it keeps itself (root-owned tree);
                    // this one is in the user's quarantine and needs root → Terminal.
                    // Why this row has no restore button (TJ, 2026-12-12); it
                    // has a tick box since 1.12.1, for deleting.
                    Text("Dieser Eintrag liegt in deiner eigenen Quarantäne, betrifft aber einen Ort außerhalb deines Benutzerordners. Zurücklegen darf dort nur root, und das Hilfsprogramm fasst nur Einträge an, die es selbst angelegt hat. Deshalb gibt es hier keinen Knopf zum Wiederherstellen; das Kästchen der Zeile gilt nur für „Endgültig löschen“.")
                        .font(.callout).foregroundStyle(.secondary)
                    // With --apply, as in the sheets: without it the command only plans.
                    let command = ActionRequest.restore(quarantine: entry.name).cliCommand(apply: true)
                    Text("Wiederherstellen nur im Terminal:").font(.callout)
                    Text(command).font(.caption.monospaced()).textSelection(.enabled)
                    Button("Befehl kopieren") {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(command, forType: .string)
                    }
                } else if holding != .empty && holding != .restored {
                    Button("Wiederherstellen…") { sheet = QuarantineSheet(name: entry.name, purge: false) }
                }
                Button("Im Finder zeigen") { revealInFinder(model.directory(of: entry)) }
                Button("Endgültig löschen…", role: .destructive) {
                    sheet = QuarantineSheet(name: entry.name, purge: true, system: system)
                }
                .help("Endgültig löschen — zeigt erst den Plan. Danach sind die Dateien dieses Eintrags weg, ohne Rückweg.")
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $undoing) { UpdateUndoSheet(entry: entry) }
        .sheet(item: $sheet) { target in
            ActionSheet(request: target.request, performer: Performer.make(store: store)) {
                // After the sheet is gone: a purged entry takes this detail
                // (and its sheet) out of the hierarchy (review 2026-11-01).
                DispatchQueue.main.async {
                    model.reload()
                    Task { await model.measure() }
                }
                Task { await store.refresh(reuseBTM: true, reason: .action) }
            }
            .environment(helper)
            .environment(watch)
            .environment(queue)
        }
    }

    /// An update's entry whose app still has something at its place: the
    /// way back is the kit's swap. When the place is free (the new version
    /// was thrown away), the entry goes back like any other — by a move.
    static func swapsBack(_ entry: QuarantineManifest) -> Bool {
        entry.kind == "update" && entry.moves.contains { QuarantineModel.exists($0.original) }
    }

    /// An entry of the user's quarantine that moves something outside the
    /// home: only root can put it back, and the helper restores only its own
    /// entries (review 2026-09-27) — so the way back is the Terminal.
    static func terminalOnly(_ entry: QuarantineManifest, system: Bool) -> Bool {
        !system && entry.moves.contains { !$0.original.hasPrefix(NSHomeDirectory() + "/") }
    }

    /// What the entry was about: the package, the app's bundle id, or the entry.
    static func title(of entry: QuarantineManifest) -> String {
        QuarantineModel.title(of: entry)
    }

    /// An entry's name without its timestamp — short enough for one line of a note.
    static func shortName(_ name: String) -> String {
        guard let marker = name.range(of: "Z-") else { return name }
        return String(name[marker.upperBound...])
    }

    /// The kind of cleanup that made the entry, in words.
    static func kindLabel(_ kind: String) -> String {
        switch kind {
        case "app-leftovers": return String(localized: "App-Reste")
        case "uninstall": return String(localized: "Paket deinstalliert")
        case "remove": return String(localized: "Eintrag entfernt")
        case "update": return String(localized: "App aktualisiert (alte Version)")
        default: return kind
        }
    }

    /// The holding in one or two words.
    static func holdingLabel(_ holding: QuarantineModel.Holding) -> String {
        switch holding {
        case .complete: return String(localized: "in der Quarantäne")
        case .partial(let held, let total):
            return held == 0 ? String(localized: "nur der Paketbeleg") : String(localized: "\(held) von \(total) Pfaden")
        case .empty: return String(localized: "leer")
        case .restored: return String(localized: "wiederhergestellt")
        }
    }

    /// What the holding means for the user.
    static func holdingExplanation(_ holding: QuarantineModel.Holding) -> String {
        switch holding {
        case .complete:
            return String(localized: "Alles liegt hier und lässt sich wiederherstellen.")
        case .partial:
            return String(localized: "Ein Teil kam in die Quarantäne, der Rest blieb an seinem Ort — meist, weil macOS das Verschieben verweigert hat (Daten einer anderen App ohne Festplattenvollzugriff). Wiederherstellen bringt zurück, was hier liegt.")
        case .empty:
            return String(localized: "Hier liegt keine Datei — meist hat macOS schon den ersten Schritt verweigert, und die Dateien sind an ihrem Ort geblieben. Der Eintrag kann weg: „Leere Einträge entfernen“ oder „Endgültig löschen…“.")
        case .restored:
            return String(localized: "Die Dateien sind zurück an ihrem Ort. Der Eintrag ist nur noch das Protokoll davon.")
        }
    }
}

/// Settings › Quarantäne: after how many days an entry is suggested for
/// deletion. The setting is the kit's, shared with the Terminal
/// (`launchkeeper quarantine list --suggest-after-days`).
struct QuarantineSettingsSection: View {
    @Environment(QuarantineModel.self) private var model
    @State private var failure: String?

    /// The choices offered; a value set in the Terminal is added when it is another one.
    private var choices: [Int] {
        let standard = [30, 60, 90, 180, 365, 0]
        return standard.contains(model.suggestAfterDays) ? standard : [model.suggestAfterDays] + standard
    }

    var body: some View {
        Section("Quarantäne") {
            Picker("Zum Löschen vorschlagen", selection: Binding(get: { model.suggestAfterDays },
                                                                set: { failure = model.setSuggestAfterDays($0) })) {
                ForEach(choices, id: \.self) { Text(QuarantineText.threshold($0)).tag($0) }
            }
            Text("Ältere Einträge stehen in der Quarantäne unter „Fällig“ und lassen sich dort gesammelt löschen — nach Rückfrage. LaunchKeeper löscht nichts von selbst; „nie“ schaltet den Vorschlag ab.")
                .font(.callout).foregroundStyle(.secondary)
            if let failure { Text(failure).font(.callout).foregroundStyle(.red) }
        }
        .onAppear { model.reload() }
    }
}

/// The open sheet of the Quarantine view: restore or purge one entry
/// (`sheet(item:)` needs `Identifiable`).
struct QuarantineSheet: Identifiable {
    /// The entry's name.
    let name: String
    /// `true` deletes for good, `false` restores.
    let purge: Bool
    /// The entry sits in the helper's root-owned store (purge goes to the helper).
    var system = false
    var id: String { (purge ? "purge:" : "restore:") + name }

    /// The action the sheet runs.
    var request: ActionRequest {
        purge ? .purge(quarantine: name, system: system) : .restore(quarantine: name)
    }
}
