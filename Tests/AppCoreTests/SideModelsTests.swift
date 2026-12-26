//
//  SideModelsTests.swift
//  AppCoreTests — leftovers (off-main load, gone-only default), dedicated
//  sidebar views, quarantine listing, signature-check target selection.
//

import XCTest
@testable import AppCore
import LaunchKeeperKit

@MainActor
final class SideModelsTests: XCTestCase {
    func testLeftoversLoadOffMainAndShowOnlyGoneByDefault() async {
        let model = LeftoversModel(loader: {
            XCTAssertFalse(Thread.isMainThread)
            return [SideModelsTests.make("org.gone.App", .gone(["x"])),
                    SideModelsTests.make("com.vendor.Installed", .present("installed")),
                    SideModelsTests.make("org.tool.cli", .noAppEvidence)]
        })
        await model.reload()
        XCTAssertTrue(model.loaded)
        XCTAssertEqual(model.visible.map(\.bundleIdentifier), ["org.gone.App"])
        XCTAssertEqual(model.goneCount, 1)
        model.showAll = true
        XCTAssertEqual(model.visible.count, 3)
    }

    nonisolated static func make(_ id: String, _ presence: AppPresence) -> AppLeftoverCandidate {
        AppLeftoverCandidate(bundleIdentifier: id, paths: [], presence: presence, appEvidence: [])
    }

    func testViewSelectionsAreNotInventoryAndCountNothing() {
        let store = InventoryStore(scanner: { _ in ScanReport(items: [], uncorrelated: [], warnings: []) })
        let item = BackgroundItem(key: "com.vendor.a", displayName: "a", type: .launchAgentUser,
                                  path: "/Users/alice/Library/LaunchAgents/com.vendor.a.plist", label: "com.vendor.a",
                                  domain: .user)
        store.apply(ScanReport(items: [item], uncorrelated: [], warnings: []))
        for selection in [SidebarSelection.background, .receipts, .leftovers, .quarantine] {
            XCTAssertFalse(selection.isInventory)
            XCTAssertEqual(store.count(selection), 0)
        }
        XCTAssertTrue(SidebarSelection.all.isInventory)
    }

    func testQuarantineModelListsManifests() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lk-app-q-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: root) }
        let store = QuarantineStore(root: root)
        let manifest = QuarantineManifest(name: "2026-09-26-120000Z-uninstall-com.vendor.x", kind: "uninstall",
                                          createdAt: "2026-09-26T12:00:00Z", toolVersion: "0.9.2",
                                          packageIdentifier: "com.vendor.x", version: "1.0",
                                          moves: [QuarantineMove(original: "/Library/Vendor/x", quarantined: root + "/x",
                                                                 kind: "file")],
                                          receiptCopies: [], forgot: false, status: "applied-ok", notes: [])
        XCTAssertNil(store.write(manifest))
        let model = QuarantineModel(roots: [root], expiry: QuarantineExpiry(home: root))
        model.reload()
        XCTAssertEqual(model.entries.map(\.packageIdentifier), ["com.vendor.x"])
    }

    /// An entry of the user's quarantine that came from outside the home has a
    /// tick box (the app can delete it) but is not offered for restoring.
    func testTickBoxAndRestoreAreDecidedSeparately() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lk-app-q-\(UUID().uuidString)").path
        defer { try? FileManager.default.removeItem(atPath: root) }
        try FileManager.default.createDirectory(atPath: root, withIntermediateDirectories: true)
        let store = QuarantineStore(root: root)
        func entry(_ name: String, original: String, held: Bool) -> QuarantineManifest {
            let kept = root + "/" + name + ".payload"
            if held { FileManager.default.createFile(atPath: kept, contents: Data("x".utf8)) }
            return QuarantineManifest(name: name, kind: "leftovers", createdAt: "2026-12-26T12:00:00Z", toolVersion: "0.21.0",
                                      packageIdentifier: name, version: nil,
                                      moves: [QuarantineMove(original: original, quarantined: kept, kind: "file")],
                                      receiptCopies: [], forgot: false, status: "applied-ok", notes: [])
        }
        let outside = entry("2026-12-26-120000Z-a", original: "/Applications/Vendor.app", held: true)
        let inside = entry("2026-12-26-120001Z-b", original: NSHomeDirectory() + "/Library/Caches/com.vendor.b", held: true)
        let empty = entry("2026-12-26-120002Z-c", original: "/Applications/Other.app", held: false)
        for manifest in [outside, inside, empty] { XCTAssertNil(store.write(manifest)) }
        let model = QuarantineModel(roots: [root], expiry: QuarantineExpiry(home: root))
        model.reload()
        XCTAssertTrue(model.isMarkable(outside))
        XCTAssertFalse(model.isRestorableInApp(outside))
        XCTAssertTrue(model.isMarkable(inside))
        XCTAssertTrue(model.isRestorableInApp(inside))
        XCTAssertFalse(model.isMarkable(empty))
        XCTAssertFalse(model.isRestorableInApp(empty))

        // The action bar, the row menu and the batch panel ask the same lists.
        let all = Set([outside, inside, empty].map(\.name) + ["not-listed"])
        XCTAssertEqual(model.restoreItems(for: all, origin: "Q").map(\.title), [inside.name])
        XCTAssertEqual(model.purgeItems(for: all, origin: "Q").map(\.title), [outside.name, inside.name])
        XCTAssertEqual(model.purgeItems(for: [inside.name], origin: "Q").map(\.action),
                       [.purge(quarantine: inside.name, system: false)])
        XCTAssertTrue(model.restoreItems(for: [], origin: "Q").isEmpty)
    }

    /// The filters of the two actions, each on its own: an update's entry is
    /// not restored by a plain move, a system entry from outside the home
    /// is, a restored entry gives nothing, and what only root may delete is
    /// left out of "delete for good" once it was measured.
    func testActionListsLeaveOutWhatTheActionDoesNotFit() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent("lk-app-q-\(UUID().uuidString)").path
        let own = base + "/own", system = base + "/system"
        let locked = own + "/2026-12-26-120003Z-locked/files"
        defer {
            chmod(locked, 0o755)
            try? FileManager.default.removeItem(atPath: base)
        }
        for directory in [own, system, locked] {
            try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        }
        func entry(_ name: String, kind: String = "leftovers", original: String, in root: String,
                   status: String = "applied-ok", payload: String? = nil) -> QuarantineManifest {
            let kept = payload ?? root + "/" + name + ".payload"
            if payload == nil { FileManager.default.createFile(atPath: kept, contents: Data("x".utf8)) }
            return QuarantineManifest(name: name, kind: kind, createdAt: "2026-12-26T12:00:00Z", toolVersion: "0.21.0",
                                      packageIdentifier: name, version: nil,
                                      moves: [QuarantineMove(original: original, quarantined: kept, kind: "file")],
                                      receiptCopies: [], forgot: false, status: status, notes: [])
        }
        let home = NSHomeDirectory() + "/Library/Caches/"
        let update = entry("2026-12-26-120000Z-update", kind: "update", original: home + "a", in: own)
        let restored = entry("2026-12-26-120001Z-restored", original: home + "b", in: own, status: "restored")
        let fromSystem = entry("2026-12-26-120002Z-system", original: "/Library/Vendor/x", in: system)
        // A file in a folder the user may not write to: only root deletes it.
        FileManager.default.createFile(atPath: locked + "/x", contents: Data("x".utf8))
        let lockedEntry = entry("2026-12-26-120003Z-locked", original: home + "c", in: own, payload: locked + "/x")
        for manifest in [update, restored, lockedEntry] { XCTAssertNil(QuarantineStore(root: own).write(manifest)) }
        XCTAssertNil(QuarantineStore(root: system).write(fromSystem))
        chmod(locked, 0o555)

        let model = QuarantineModel(roots: [own, system], expiry: QuarantineExpiry(home: base))
        model.reload()
        let all = Set(model.entries.map(\.name))
        XCTAssertEqual(all.count, 4)
        XCTAssertTrue(model.isSystemEntry(fromSystem))
        XCTAssertFalse(model.isSystemEntry(update))
        XCTAssertEqual(model.restoreItems(for: all, origin: "Q").map(\.title), [fromSystem.name, lockedEntry.name])
        XCTAssertEqual(model.purgeItems(for: [fromSystem.name], origin: "Q").map(\.action),
                       [.purge(quarantine: fromSystem.name, system: true)])
        XCTAssertFalse(model.purgeItems(for: all, origin: "Q").map(\.title).contains(restored.name))

        await model.measure()
        XCTAssertEqual(model.needsTerminal, [lockedEntry.name])
        XCTAssertEqual(model.purgeItems(for: all, origin: "Q").map(\.title), [update.name, fromSystem.name])
    }

    func testQuarantineTitlesSpellOutTheKindOfARemovedItem() {
        func entry(package: String? = nil, notes: [String]) -> QuarantineManifest {
            QuarantineManifest(name: "2026-09-26-120000Z-remove-x", kind: "remove", createdAt: "2026-09-26T12:00:00Z",
                               toolVersion: "0.9.5", packageIdentifier: package, version: nil, moves: [],
                               receiptCopies: [], forgot: false, status: "applied-ok", notes: notes)
        }
        // The key prefix is the kit's, not the reader's (TJ, 2026-12-12).
        let helper = QuarantineModel.title(of: entry(notes: ["helper:com.microsoft.office.licensingV2.helper", "why"]))
        XCTAssertFalse(helper.hasPrefix("helper:"))
        XCTAssertTrue(helper.hasSuffix("com.microsoft.office.licensingV2.helper"))
        XCTAssertFalse(QuarantineModel.title(of: entry(notes: ["startupitem:WAZUH"])).contains("startupitem:"))
        XCTAssertTrue(QuarantineModel.title(of: entry(notes: ["shell:/etc/paths.d/x"])).hasSuffix("/etc/paths.d/x"))
        // A launchd label, an unknown prefix and a bare prefix stay as they are.
        XCTAssertEqual(QuarantineModel.title(of: entry(notes: ["com.vendor.agent"])), "com.vendor.agent")
        XCTAssertEqual(QuarantineModel.title(of: entry(notes: ["future:thing"])), "future:thing")
        XCTAssertEqual(QuarantineModel.readable(key: "helper:"), "helper:")
        // The package wins; without notes the entry's name stands in.
        XCTAssertEqual(QuarantineModel.title(of: entry(package: "com.vendor.x", notes: ["helper:y"])), "com.vendor.x")
        XCTAssertEqual(QuarantineModel.title(of: entry(notes: [])), "2026-09-26-120000Z-remove-x")
    }

    func testSignatureTargetIsTheBundleForBundleSignedTypes() {
        let ext = BackgroundItem(key: "ext:x", displayName: "x", type: .appExtension,
                                 path: "/Applications/X.app/Contents/PlugIns/X.appex", executable: "/bin/should-not-win")
        XCTAssertEqual(SignatureCheck.target(of: ext), "/Applications/X.app/Contents/PlugIns/X.appex")
        let agent = BackgroundItem(key: "a", displayName: "a", type: .launchAgentUser,
                                   path: "/Users/alice/Library/LaunchAgents/a.plist", executable: "/opt/a/bin/a")
        XCTAssertEqual(SignatureCheck.target(of: agent), "/opt/a/bin/a")
    }
}
