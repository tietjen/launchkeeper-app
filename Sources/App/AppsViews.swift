//
//  AppsViews.swift
//  LaunchKeeper — the "Apps" view (ledger project, kit 0.17): every
//  installed app, what starts on its behalf and what on disk belongs to it.
//
//  The view explains and removes nothing. Guiding rule of the ledger:
//  rather suggest too little than too much — so every line says by which
//  rule it is tied to the app and how sure that is.
//

import SwiftUI
import AppCore
import LaunchKeeperKit

/// The app list: installed apps, then entries whose app lies elsewhere or
/// is gone, then entries no rule ties to an app.
struct AppsPane: View {
    @Environment(AppsModel.self) private var model
    @Environment(InventoryStore.self) private var store

    /// What a new grouping depends on: a new scan, or the Apple toggle.
    private struct GroupingKey: Equatable {
        let scan: Date?
        let hideApple: Bool
    }

    var body: some View {
        @Bindable var model = model
        Group {
            if !model.loaded {
                VStack(spacing: 10) {
                    ProgressView()
                    Text("Lese die installierten Apps und ihre Signaturen …").foregroundStyle(.secondary)
                }
            } else {
                let installed = model.installed
                let others = model.others
                let ambiguous = model.ambiguousNames
                List(selection: $model.selection) {
                    Section {
                        PaneIntro(text: "Jede App aus den Programmordnern: was in ihrem Namen automatisch startet und was auf der Platte zu ihr gehört. Zu jeder Zeile steht, woran LaunchKeeper das erkennt und wie sicher es ist. Diese Ansicht erklärt nur — sie ändert nichts.")
                    }
                    if installed.isEmpty && others.isEmpty {
                        Text("Nichts passt zur Suche oder zum Filter.").foregroundStyle(.secondary)
                    }
                    if !installed.isEmpty {
                        Section("Installiert (\(installed.count))") {
                            ForEach(installed) { group in
                                AppRow(group: group, showPath: ambiguous.contains(group.name.lowercased()))
                                    .tag(group.id)
                            }
                        }
                    }
                    if !others.isEmpty {
                        Section("Nicht in den Programmordnern") {
                            ForEach(others) { group in AppRow(group: group, showPath: true).tag(group.id) }
                        }
                    }
                }
                .searchable(text: $model.search, placement: .toolbar, prompt: "Name, Bundle-ID, Team, Pfad …")
            }
        }
        .toolbar {
            Toggle(isOn: $model.onlyWithEntries) { Label("Nur Apps, die etwas starten", systemImage: "bolt") }
                .help("Nur Apps, die etwas starten — blendet Apps aus, in deren Namen nichts automatisch startet.")
            Button { Task { await model.reload() } } label: { Label("Apps neu lesen", systemImage: "arrow.clockwise") }
                .disabled(model.isLoading)
                .help("Apps neu lesen — liest die Programmordner und die Signaturen erneut; das Inventar liest „Neu einlesen“ weiter links (⌘R).")
        }
        .task { if !model.loaded { await model.reload() } }
        // A new scan or the Apple toggle changes what stands under the apps.
        .task(id: GroupingKey(scan: store.lastScan, hideApple: store.hideApple)) {
            await model.regroup(store.rows.filter { !(store.hideApple && $0.isAppleInternal) }.map(\.item))
        }
    }
}

/// One line of the app list: icon, name, identifier, and how many entries
/// start on the app's behalf.
struct AppRow: View {
    let group: AppGroup
    /// Shows the path under the name — for names that occur twice and for
    /// bundles outside the application folders.
    let showPath: Bool

    var body: some View {
        HStack(spacing: 8) {
            AppIcon(group: group).frame(width: 22, height: 22)
            VStack(alignment: .leading, spacing: 1) {
                Text(AppsText.name(group))
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer()
            if group.present == false {
                Text("fehlt").font(.caption).foregroundStyle(.orange)
                    .help("Das Bundle, auf das die Einträge zeigen, gibt es nicht mehr.")
            }
            if !group.members.isEmpty {
                Text(verbatim: "\(group.members.count)").font(.callout).monospacedDigit().foregroundStyle(.secondary)
                    .help("So viele Einträge des Inventars starten im Namen dieser App.")
            }
        }
    }

    /// Bundle id for an installed app; the path where it is needed to tell rows apart.
    private var subtitle: String {
        let path = group.bundlePath.map(AppsText.short) ?? ""
        guard let id = group.app?.bundleIdentifier else { return path }
        return showPath ? id + " · " + path : id
    }
}

/// The app's icon from the Finder; a neutral symbol when there is no bundle.
struct AppIcon: View {
    let group: AppGroup

    var body: some View {
        // Only for apps in the application folders: a bundle elsewhere may
        // lie in Downloads or on a volume, and reading its icon there could
        // raise the system's folder-access dialog (review 2026-12-16, S4).
        if group.kind == .installed, let path = group.bundlePath {
            Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().interpolation(.high)
        } else {
            Image(systemName: group.kind == .none ? "questionmark.square.dashed" : "app.dashed")
                .resizable().scaledToFit().foregroundStyle(.secondary)
        }
    }
}

/// Detail of one row: the app, what starts on its behalf, and its ledger.
struct AppDetail: View {
    let group: AppGroup
    @Environment(AppsModel.self) private var model
    @Environment(InventoryStore.self) private var store
    @AppStorage("expertMode") private var expertMode = false
    /// Whether the ledger could look into containers — read when the detail appears.
    @State private var access = FullDiskAccess.unknown

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    AppIcon(group: group).frame(width: 40, height: 40)
                    Text(AppsText.name(group)).font(.title3).bold()
                }
                if let app = group.app {
                    LabeledContent("Bundle-ID") { Text(app.bundleIdentifier).textSelection(.enabled) }
                    if let version = app.version { LabeledContent("Version", value: version) }
                    LabeledContent("Team") {
                        Text(app.teamIdentifier ?? String(localized: "nicht signiert oder ohne Team"))
                            .textSelection(.enabled)
                    }
                } else if group.kind == .none {
                    Text("Einträge, die keine Regel einer App zuordnet: Shell-Profile, Pfad-Einträge, Dienste ohne Bundle. Das ist kein Mangel — vieles davon gehört zu keinem Programm mit Fenster.")
                        .foregroundStyle(.secondary)
                } else {
                    Text(group.present == false
                         ? "Die Einträge zeigen auf ein Bundle, das es nicht mehr gibt."
                         : "Die Einträge zeigen auf ein Bundle außerhalb der Programmordner — etwa ein Hilfsprogramm in der Library, eine App aus Homebrew oder ein Entwickler-Build. Ein Protokoll führt LaunchKeeper nur für Apps in den Programmordnern.")
                        .foregroundStyle(.secondary)
                }
                if let path = group.bundlePath {
                    LabeledContent("Ort") { Text(path).textSelection(.enabled) }
                    if group.present != false {
                        Button("Im Finder zeigen") { revealInFinder(path) }
                    }
                }
            }
            Section(group.members.isEmpty ? "Startet automatisch" : "Startet automatisch (\(group.members.count))") {
                if group.members.isEmpty {
                    Text(store.rows.isEmpty
                         ? "Das Inventar ist noch nicht eingelesen (⌘R)."
                         : "Im Namen dieser App startet nichts von selbst.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(group.members.enumerated()), id: \.offset) { _, member in
                    MemberRow(member: member, expert: expertMode)
                }
            }
            if group.kind == .installed { ledgerSections }
        }
        .formStyle(.grouped)
        // Again after a reload: it forgets the ledgers.
        .task(id: "\(model.generation) \(group.id)") {
            access = FullDiskAccess.status()
            await model.loadLedger(for: group.id)
        }
    }

    /// The ledger, one section per confidence level.
    @ViewBuilder private var ledgerSections: some View {
        if let entries = model.ledgers[group.id] {
            ForEach(LedgerSection.build(entries)) { section in
                Section {
                    ForEach(section.entries, id: \.path) { LedgerRow(entry: $0, expert: expertMode) }
                } header: {
                    Text(verbatim: "\(AppsText.confidence(section.confidence)) (\(section.entries.count))")
                } footer: {
                    Text(AppsText.explain(section.confidence))
                }
            }
            Section {
                if access != .granted {
                    Label("Ohne Festplattenvollzugriff schaut LaunchKeeper nicht in die Container anderer Apps. Jeder Container gilt deshalb als „enthält deine Daten“.",
                          systemImage: "lock")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Label("Deine Ordner — Dokumente, Schreibtisch, Downloads, Bilder, Musik, Filme, iCloud Drive — stehen nie in dieser Liste, auch wenn die App dort etwas abgelegt hat.",
                      systemImage: "hand.raised")
                    .font(.callout).foregroundStyle(.secondary)
            }
        } else {
            Section("Gehört zur App") {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Suche, was zu dieser App gehört …").foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// One inventory entry that starts on the app's behalf, with the way to it.
struct MemberRow: View {
    let member: AppGroupMember
    let expert: Bool
    @Environment(InventoryStore.self) private var store

    var body: some View {
        let row = store.row(for: member.key)
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(row?.name ?? member.key)
                HStack(spacing: 6) {
                    if let row { Text(row.category) }
                    if let rule = member.rule {
                        Text(AppsText.tie(rule))
                        ConfidenceTag(confidence: rule.confidence)
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
                if expert, !member.detail.isEmpty {
                    Text(member.detail).font(.caption).foregroundStyle(.tertiary).textSelection(.enabled)
                }
            }
            Spacer()
            if row != nil {
                Button("Im Inventar zeigen") { store.reveal(key: member.key) }
                    .help("Öffnet „Alle Einträge“ mit diesem Eintrag — dort stehen Erklärung und Aktionen.")
            }
        }
    }
}

/// One ledger entry: where it lies, what it is, by which rule it is the app's.
struct LedgerRow: View {
    let entry: LedgerEntry
    let expert: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(AppsText.short(entry.path)).textSelection(.enabled).lineLimit(2).truncationMode(.middle)
                .help(entry.path)
            Text(verbatim: "\(AppsText.kind(entry.kind)) · \(AppsText.rule(entry.rule))")
                .font(.caption).foregroundStyle(.secondary)
            if entry.userData {
                Label("Enthält vermutlich deine Daten — wird nie zum Entfernen vorgeschlagen.", systemImage: "person.text.rectangle")
                    .font(.caption).foregroundStyle(.blue)
            }
            if let caveat = entry.caveat {
                Label("Mit Vorbehalt — deshalb höchstens „wahrscheinlich“.", systemImage: "exclamationmark.triangle")
                    .font(.caption).foregroundStyle(.orange).help(caveat)
                if expert { Text(caveat).font(.caption).foregroundStyle(.tertiary).textSelection(.enabled) }
            }
            if entry.needsRoot {
                Label("Liegt in einem Systemordner — Ändern braucht Administratorrechte.", systemImage: "lock.shield")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if expert, !entry.detail.isEmpty {
                Text(entry.detail).font(.caption).foregroundStyle(.tertiary).textSelection(.enabled)
            }
        }
        .contextMenu {
            Button("Im Finder zeigen") { revealInFinder(entry.path) }
            Button("Pfad kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(entry.path, forType: .string)
            }
        }
    }
}

/// A small word for a confidence level — the word carries it, the colour only helps.
struct ConfidenceTag: View {
    let confidence: LedgerConfidence

    var body: some View {
        Text(AppsText.confidence(confidence))
            .padding(.horizontal, 5).padding(.vertical, 1)
            .background(color.opacity(0.18), in: Capsule())
    }

    private var color: Color {
        switch confidence {
        case .certain: return .green
        case .likely: return .yellow
        case .unclear: return .gray
        }
    }
}

/// The view's words for the kit's rules and kinds.
enum AppsText {
    /// The row's name; the group no rule reaches has none of its own.
    static func name(_ group: AppGroup) -> String {
        group.kind == .none ? String(localized: "Ohne App") : group.name
    }

    /// A path with the home folder as "~".
    static func short(_ path: String) -> String {
        let home = NSHomeDirectory()
        return path == home || path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
    }

    /// A confidence level in one word.
    static func confidence(_ confidence: LedgerConfidence) -> String {
        switch confidence {
        case .certain: return String(localized: "Sicher")
        case .likely: return String(localized: "Wahrscheinlich")
        case .unclear: return String(localized: "Unklar")
        }
    }

    /// What a confidence level means for a ledger entry.
    static func explain(_ confidence: LedgerConfidence) -> String {
        switch confidence {
        case .certain:
            return String(localized: "Trägt genau die Bundle-ID der App, ist ein Container, der sie nennt, oder ein Dienst, der Code aus dem Bundle ausführt oder die App als zugehörig nennt.")
        case .likely:
            return String(localized: "Passt zur App über einen Namensanfang, ein Label oder eine App-Gruppe — meist richtig, aber nicht beweisbar.")
        case .unclear:
            return String(localized: "Nur der Name stimmt überein. Zum Ansehen aufgeführt, nie als Vorschlag.")
        }
    }

    /// Why a ledger entry is the app's.
    static func rule(_ rule: LedgerRule) -> String {
        switch rule {
        case .application: return String(localized: "die App selbst")
        case .exactIdentifier: return String(localized: "heißt wie die Bundle-ID")
        case .containerMetadata: return String(localized: "Container nennt die Bundle-ID")
        case .groupEntitlement: return String(localized: "App-Gruppe aus der Signatur")
        case .serviceInBundle: return String(localized: "Dienst startet ein Programm aus dem Bundle")
        case .serviceAssociated: return String(localized: "Dienst nennt die App als zugehörig")
        case .identifierPrefix: return String(localized: "Name beginnt mit der Bundle-ID")
        case .serviceLabel: return String(localized: "Label des Dienstes beginnt mit der Bundle-ID")
        case .groupContainer: return String(localized: "Gruppen-Container trägt die Bundle-ID")
        case .nameOnly: return String(localized: "nur der Name der App")
        }
    }

    /// Why an inventory entry stands under the app.
    static func tie(_ rule: AppTieRule) -> String {
        switch rule {
        case .programInBundle: return String(localized: "liegt im Bundle")
        case .registeredByApp: return String(localized: "von der App angemeldet")
        case .registeredByName: return String(localized: "unter dem Namen der App angemeldet")
        case .hostApp: return String(localized: "die App ist der Wirt")
        case .exactIdentifier: return String(localized: "trägt die Bundle-ID")
        case .identifierPrefix: return String(localized: "Kennung beginnt mit der Bundle-ID")
        case .onlyAppOfTeam: return String(localized: "einzige App dieses Teams")
        }
    }

    /// What kind of thing a ledger entry is.
    static func kind(_ kind: String) -> String {
        switch kind {
        case "application": return String(localized: "App")
        case "application-scripts": return String(localized: "Skripte der App")
        case "application-support": return String(localized: "Daten der App")
        case "caches": return String(localized: "Zwischenspeicher")
        case "container": return String(localized: "Container")
        case "group-container": return String(localized: "Gruppen-Container")
        case "cookies", "http-cookies": return String(localized: "Cookies")
        case "http-storage", "webkit": return String(localized: "Web-Daten")
        case "logs": return String(localized: "Protokolle")
        case "preferences": return String(localized: "Einstellungen der App")
        case "saved-state": return String(localized: "Fensterzustand")
        case "privileged-helper": return String(localized: "Hilfsprogramm mit Systemrechten")
        case "launch-agent": return String(localized: "Hintergrunddienst")
        case "launch-daemon": return String(localized: "Systemdienst")
        default: return kind
        }
    }
}
