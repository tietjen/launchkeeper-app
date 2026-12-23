//
//  OverviewView.swift
//  LaunchKeeper — the start page "Übersicht" (v2 Phase 4): tiles that say
//  what there is to do and lead to the list behind each number.
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// The start page: "Zu tun" (only what asks for the user) and "Zustand".
///
/// The pane gathers plain numbers from the app's models; what becomes a
/// tile and what it says is `OverviewSummary.build` in AppCore (tested there).
struct OverviewPane: View {
    @Environment(InventoryStore.self) private var store
    @Environment(WatchModel.self) private var watch
    @Environment(QueueModel.self) private var queue
    @Environment(QuarantineModel.self) private var quarantine
    @Environment(LeftoversModel.self) private var leftovers
    @Environment(HelperStatus.self) private var helper
    @Environment(LedgerServiceModel.self) private var ledgerService
    @Environment(UpdatesModel.self) private var updates
    @Environment(\.openSettings) private var openSettings
    /// The app's own Full Disk Access, probed when the pane appears.
    @State private var access = FullDiskAccess.unknown

    private let columns = [GridItem(.adaptive(minimum: 230, maximum: 360), spacing: 12, alignment: .top)]

    var body: some View {
        let summary = OverviewSummary.build(from: input)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PaneIntro(text: "Was auf diesem Mac gerade deine Aufmerksamkeit verdient — und in welchem Zustand LaunchKeeper selbst ist. Ein Klick auf eine Kachel öffnet die Liste dahinter.")
                Text("Zu tun").font(.title2).bold()
                if summary.todo.isEmpty {
                    nothingToDo
                } else {
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                        ForEach(summary.todo) { tile in OverviewTileView(tile: tile) { open(tile) } }
                    }
                }
                Text("Zustand").font(.title2).bold().padding(.top, 6)
                LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                    ForEach(summary.state) { tile in OverviewTileView(tile: tile) { open(tile) } }
                }
            }
            .padding(16)
            // Room for the status capsule at the bottom of the window.
            .padding(.bottom, 40)
        }
        .toolbar {
            if store.recentCount > 0 {
                Button { store.markAllSeen() } label: { Label("Als gesehen markieren", systemImage: "checkmark.circle") }
                    .help("Als gesehen markieren — „Neu seit letztem Blick“ beginnt wieder bei null. An den Einträgen ändert das nichts.")
            }
        }
        .task {
            access = FullDiskAccess.status()
            helper.refresh()
            ledgerService.refresh()
            quarantine.reload()
            await quarantine.measure()
        }
    }

    /// The empty state: nothing asks for the user.
    private var nothingToDo: some View {
        HStack(spacing: 12) {
            Image(systemName: store.rows.isEmpty ? "hourglass" : "checkmark.seal.fill")
                .font(.largeTitle).foregroundStyle(store.rows.isEmpty ? Color.secondary : Color.green)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.rows.isEmpty ? "Das Inventar wird eingelesen …" : "Nichts zu tun").font(.title3).bold()
                Text(store.rows.isEmpty
                     ? "Sobald es da ist, steht hier, was deine Aufmerksamkeit verdient."
                     : "Keine neuen Einträge, nichts Verwaistes, keine offenen Aufträge, nichts Fälliges in der Quarantäne.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    /// Follows a tile: a view of this window, or the Settings.
    private func open(_ tile: OverviewTile) {
        switch tile.destination {
        case .view(let selection):
            // A jump shows the whole list behind the number, not a leftover search.
            if selection.isInventory { store.search = "" }
            store.selection = selection
        case .settings: openSettings()
        case .none: break
        }
    }

    /// The numbers behind the tiles, read from the models.
    private var input: OverviewInput {
        var input = OverviewInput()
        input.scanned = store.lastScan != nil
        input.entries = store.count(.all)
        input.lastScan = store.lastScan
        input.incompleteLayers = store.incompleteLayers
        input.recent = store.recentCount
        input.seenSince = store.seenSince
        input.orphans = store.count(.orphans)
        input.queueProblems = queue.items.filter(\.isProblem).count
        input.queuePending = queue.items.filter { !$0.isFinished }.count
        input.quarantineEntries = quarantine.entries.count
        input.quarantineSize = quarantine.totalSize(of: quarantine.entries)
        let due = quarantine.dueEntries
        input.quarantineDue = due.count
        input.quarantineDueSize = quarantine.totalSize(of: due)
        input.suggestAfterDays = quarantine.suggestAfterDays
        input.leftovers = leftovers.loaded ? leftovers.goneCount : nil
        input.watching = watch.isRunning
        input.watchEvents = watch.records.filter { !$0.isOwn && $0.event.kind != .removed }.count
        input.access = access
        input.ledgerService = ledgerService.condition
        input.ledgerRestartFailed = ledgerService.restartFailed
        input.ledgerUpdated = ledgerService.ledger?.lastUpdate
        input.updatesChecked = updates.checkedAt
        input.updatesAvailable = updates.availableCount
        switch helper.status {
        case .requiresApproval: input.helper = .needsApproval
        case .enabled: input.helper = helper.isOutdated ? .outdated(running: helper.version) : .ready(version: helper.version)
        default: input.helper = .notSetUp
        }
        return input
    }
}

/// One tile: symbol, title, the big figure and what it means.
struct OverviewTileView: View {
    let tile: OverviewTile
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Label(OverviewText.title(tile.kind), systemImage: OverviewText.symbol(tile.kind))
                        .font(.headline).foregroundStyle(color)
                    Spacer()
                    if tile.destination != .none {
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                Text(tile.value).font(.system(size: 30, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(tile.detail).font(.callout).foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 128, alignment: .topLeading)
            .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(color.opacity(tile.weight == .neutral ? 0 : 0.35)))
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
        .disabled(tile.destination == .none)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: "\(OverviewText.title(tile.kind)): \(tile.value). \(tile.detail)"))
    }

    /// The tile's colour by weight.
    private var color: Color {
        switch tile.weight {
        case .attention: return .orange
        case .problem: return .red
        case .neutral: return .primary
        case .good: return .green
        }
    }
}

/// The right column next to the overview: what is new, by name, and what
/// "seen" means.
struct OverviewAside: View {
    @Environment(InventoryStore.self) private var store

    var body: some View {
        let recent = store.rows.filter { store.recentKeys.contains($0.id) && !(store.hideApple && $0.isAppleInternal) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        Form {
            Section("Neu seit letztem Blick") {
                if recent.isEmpty {
                    Text("Nichts Neues.").foregroundStyle(.secondary)
                } else {
                    ForEach(recent.prefix(12)) { row in
                        Button { store.reveal(key: row.id) } label: {
                            VStack(alignment: .leading) {
                                Text(row.name)
                                Text(row.category).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.link)
                        .help("Zeigt den Eintrag im Inventar.")
                    }
                    if recent.count > 12 {
                        Button("Alle \(recent.count) anzeigen") { store.search = ""; store.selection = .recent }
                    }
                    Button("Als gesehen markieren") { store.markAllSeen() }
                        .help("Als gesehen markieren — „Neu seit letztem Blick“ beginnt wieder bei null. An den Einträgen ändert das nichts.")
                }
                Text("LaunchKeeper merkt sich, welche Autostart-Einträge du schon gesehen hast. Was danach dazukommt, gilt als neu — bis du es als gesehen markierst. Auch Einträge, die LaunchKeeper selbst wiederherstellt, zählen dazu.")
                    .font(.callout).foregroundStyle(.secondary)
                if let since = store.seenSince {
                    LabeledContent("Zuletzt als gesehen markiert", value: OverviewText.time(since))
                }
            }
        }
        .formStyle(.grouped)
    }
}
