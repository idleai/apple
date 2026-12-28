import AppTypes
import Foundation
import XCTest

@testable import IdleKit

final class SpecTests: XCTestCase {
    let fm = FileManager.default
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()
    var compiler: URL { package.appendingPathComponent(".deps/spec/target/release/spec") }

    func temporary(_ body: (SpecStore, URL) throws -> Void) throws {
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: base, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        let context = Checkout(folder: base, branch: "", storage: base, host: compiler)
        try body(SpecStore(context, compiler: compiler), base)
    }
    func example(_ suite: Bool) throws -> [SpecChange] {
        var goal = Goal()
        goal.name = "Our Editor"
        goal.story = "Fold 4 steps.\nKeep “start” & exit."
        goal.purpose = "Read: \u{1F43E} history"
        goal.result = "Show the last step #4"
        goal.workspace = suite
        return try goal.preview()
    }
    func testCreateReviewConflictAndRefusalToOverwrite() throws {
        for suite in [false, true] {
            try temporary { store, folder in
                let plan = try example(suite)
                _ = try store.validate(plan)
                XCTAssertFalse(fm.fileExists(atPath: folder.appendingPathComponent("spec").path))
                try store.save(plan)
                let files = try store.scan()
                XCTAssertEqual(files.count, suite ? 2 : 1)
                let doc = try XCTUnwrap(files.first { $0.format == "product" })
                XCTAssertEqual(doc.flows.first?.checks.first?.text, "Show the last step #4")
                XCTAssertThrowsError(try store.save(plan))
                let change = SpecChange(path: doc.path, base: doc.source, text: doc.source + "\n# edited\n")
                let url = folder.appendingPathComponent(doc.path)
                let external = doc.source + "\n# outside change\n"
                try Data(external.utf8).write(to: url)
                XCTAssertThrowsError(try store.save([change]))
                XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), external)
                XCTAssertThrowsError(try store.save([SpecChange(path: doc.path, base: external, text: "bad: [")]))
                XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), external)
            }
        }
    }

    func testNoSymlinkWrite() throws {
        try temporary { store, folder in
            let target = folder.appendingPathComponent("unrelated")
            try fm.createDirectory(at: target, withIntermediateDirectories: true)
            try fm.createSymbolicLink(at: folder.appendingPathComponent("spec"), withDestinationURL: target)
            XCTAssertThrowsError(try store.save(try example(false)))
            XCTAssertTrue(try fm.contentsOfDirectory(atPath: target.path).isEmpty)
        }
    }

    func testRecordedRevisionAndExplicitProduct() async throws {
        let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: folder) }
        let context = try Checkout.open(
            folder, storage: folder, host: package.appendingPathComponent("Native/target/debug/idle-mac-host"))
        let path = "design/my-product.yaml"
        let store = SpecStore(context, compiler: compiler, entries: [path])
        let original = try XCTUnwrap(try example(false).first?.text)
        let saved = original + "\n# Second version\n"
        let message = try store.saveAndRecord([SpecChange(path: path, base: nil, text: original)])
        XCTAssertTrue(message.contains("recorded"), message)
        let update = try store.saveAndRecord([SpecChange(path: path, base: original, text: saved)])
        XCTAssertTrue(update.contains("recorded"), update)
        XCTAssertEqual(try store.scan().first?.source, saved)
        try Data("future".utf8).write(to: folder.appendingPathComponent(path))
        let bridge = try Bridge(context)
        let view = try await bridge.open(connected: false)
        let rows = try XCTUnwrap(view.history.timeline.editor.window?.rows)
        let edits = rows.filter { $0.presentation.filePath == path }
        XCTAssertEqual(edits.count, 2, "\(rows.map { $0.presentation.title })")
        let change = try XCTUnwrap(edits.first)
        let docs = try await bridge.documents(change, target: .diff)
        XCTAssertEqual(docs.map(\.name), ["Before · " + path, "After · " + path])
        let record = try await bridge.documents(change, target: .record)
        XCTAssertTrue(record.first?.text.hasPrefix("Encoded record") == true)
        XCTAssertEqual(docs.map(\.text), [original, saved])
        let source = try await bridge.documents(change, target: .file)
        XCTAssertEqual(source.last?.text, saved)
        let raw = try await bridge.documents(change, target: .original)
        XCTAssertTrue(raw.contains { $0.text.contains("Save") })
        XCTAssertTrue(view.sessions.sessions.isEmpty)
    }

    func testStructuredEditsKeepCommentsAndStepBindings() throws {
        let yaml = """
            # heading
            flow:
              story: 'Keep the 🐾 and “quotes”' # story
              steps:
                - zoom: {as: member, use: host@inspect, intent: Show the file.} # note
              checks:
                stable:
                  expect: "Keep the path."
            """
        let intent = try FieldEdit(
            label: "Intent", path: "sample.yaml", source: yaml, keys: ["flow", "steps", "0", "zoom", "intent"])
        let value = "Show the file: 🐾\nLeave the workspace open."
        let modified = try intent.replacing(with: value)
        XCTAssertEqual(
            modified,
            yaml.replacingOccurrences(
                of: "Show the file.", with: "\"Show the file: 🐾\\nLeave the workspace open.\""))
        let story = try FieldEdit(label: "Story", path: "sample.yaml", source: modified, keys: ["flow", "story"])
        let second = try story.replacing(with: "Open the folder")
        XCTAssertTrue(second.contains("story: \"Open the folder\" # story"))
        let check = try FieldEdit(
            label: "Check", path: "sample.yaml", source: second, keys: ["flow", "checks", "stable", "expect"])
        XCTAssertEqual(try check.replacing(with: "Keep the path."), second)
        XCTAssertThrowsError(
            try FieldEdit(label: "Bad path", path: "sample.yaml", source: second, keys: ["missing"]))
        XCTAssertThrowsError(
            try FieldEdit(
                label: "Block", path: "sample.yaml", source: "full: >-\n  long\n  paragraph", keys: ["full"]))
    }

    func testSharedModuleAndMacRoute() throws {
        let folder = package.appendingPathComponent("Fixtures/Books")
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let store = SpecStore(try Checkout.open(folder, storage: base, host: compiler), compiler: compiler)
        let docs = try store.scan()
        XCTAssertEqual(docs.filter { $0.format == "product" }.count, 2)
        XCTAssertEqual(docs.filter { $0.format == "module" }.count, 1)
        XCTAssertTrue(docs.contains { $0.name == "macos" && !$0.screens.isEmpty })
        XCTAssertTrue(docs.flatMap(\.flows).contains { $0.id == "find-book" })
        let platform = try XCTUnwrap(docs.first { $0.name == "macos" })
        let example = try XCTUnwrap(platform.routes.first { $0.implements.contains("open-book") })
        XCTAssertEqual(example.visits, ["catalog", "page"])
        XCTAssertTrue(
            platform.screenInfo.contains { $0.id == "catalog" && $0.links.contains("screens/catalog.png") })
        XCTAssertTrue(fm.fileExists(atPath: folder.appendingPathComponent("spec/screens/catalog.png").path))
        let check = try store.validate([])
        XCTAssertTrue(check.contains("#library"))
        XCTAssertTrue(check.contains("#kiosk"))
        XCTAssertFalse(check.contains(fm.temporaryDirectory.path))
    }
}
