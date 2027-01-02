@testable import IdleKit
import XCTest

final class HistoryIntegrationTests: XCTestCase {
    func testRetainedHistoryIsSeparateFromActiveSessions() async throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: base) }
        let source = base.appendingPathComponent("first")
        let target = base.appendingPathComponent("second")
        for folder in [source, target] { try fm.createDirectory(at: folder, withIntermediateDirectories: true) }
        let from = try Checkout.open(source, storage: base)
        let to = try Checkout.open(target, storage: base)
        let writer = try Bridge(from)
        _ = try await writer.open(connected: true)
        let view = try await writer.create(title: "From an older archive")
        let id = try XCTUnwrap(view.sessions.selected)
        _ = try await writer.submit("Historical draft", to: id, key: Bridge.newID())
        let chain = from.directory.appendingPathComponent("chain")
        let manifest = try fm.contentsOfDirectory(atPath: chain.path).sorted()
        let reader = try Bridge(to)
        _ = try await reader.open(connected: false)
        let imported = try await reader.importArchive(chain)
        XCTAssertTrue(imported.sessions.sessions.isEmpty)
        let search = try await reader.timeline(.find(surface: .editor, text: "Historical draft"))
        let timeline = search.history.timeline.editor
        XCTAssertGreaterThan(
            timeline.search.total, 0,
            "\(timeline.state), \(timeline.window?.rows.map { $0.preview } ?? []), \(timeline.window?.gaps ?? []), \(String(describing:timeline.progress))"
        )
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: chain.path).sorted(), manifest)
        do {
            _ = try await reader.importArchive(chain)
            XCTFail("Replaced a retained snapshot")
        } catch {}
    }

    func testNativeRoundTrip() async throws {
        let sandbox = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let repo = sandbox.appendingPathComponent("repo")
        try FileManager.default.createDirectory(at: repo, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: sandbox) }
        _ = try Checkout.git(repo, ["init", "-b", "main"])
        _ = try Checkout.git(
            repo,
            [
                "-c", "user.name=Local", "-c", "user.email=test@localhost", "-c", "commit.gpgsign=false", "commit",
                "--allow-empty", "-m", "Start the history",
            ])
        let checkout = try Checkout.open(repo, storage: sandbox)
        let bridge = try Bridge(checkout)
        let first = try await bridge.open(connected: true)
        XCTAssertEqual(first.sessions.load, .ready)
        XCTAssertTrue(first.sessions.sessions.isEmpty)
        let commit = try XCTUnwrap(
            first.history.timeline.editor.window?.rows.first { $0.kind == .commit },
            "\(first.history.timeline.editor.state)")
        let document = try await bridge.documents(commit)
        XCTAssertTrue(document.contains { $0.text.contains("Start the history") })
        let created = try await bridge.create(title: "My new session")
        let id = try XCTUnwrap(created.sessions.selected)
        XCTAssertEqual(created.sessions.selectedHistory?.item.count, 64)
        XCTAssertTrue(created.sessions.prompts.isEmpty)
        let key = Bridge.newID()
        let text = "  first line\n🐾 second line\n"
        let sent = try await bridge.submit(text, to: id, key: key)
        XCTAssertEqual(sent.sessions.prompts.first?.text, text)
        do {
            _ = try await bridge.submit(text, to: id, key: key)
            XCTFail("Duplicate request ran")
        } catch {}
        let reply = ResultMessage(
            session: id, request: key.requestId, text: "A precise result", outcome: .succeeded)
        _ = try await bridge.finish(reply)
        _ = try await bridge.finish(reply)
        let another = try Bridge(checkout)
        let restored = try await another.open(connected: false, selected: id)
        let activity = try XCTUnwrap(restored.history.timeline.editor.window?.rows)
        XCTAssertTrue(activity.contains { $0.author == "Local member" })
        XCTAssertTrue(activity.contains { $0.author == "Provider" })
        XCTAssertTrue(
            activity.flatMap(\.relationships).contains { $0.parent == commit.occurrence },
            "Session lost the Git revision")
        XCTAssertEqual(restored.sessions.selected, id)
        XCTAssertEqual(restored.sessions.prompts.count, 1)
        XCTAssertEqual(restored.sessions.prompts.first?.text, text)
        XCTAssertEqual(restored.sessions.transcripts.map(\.text), ["A precise result"])
        XCTAssertFalse(restored.sessions.sessions[0].actions.contains(.submitInput))
        let found = try await another.timeline(.find(surface: .editor, text: "precise result"))
        XCTAssertGreaterThan(found.history.timeline.editor.search.total, 0)
        let linked = sandbox.appendingPathComponent("linked")
        _ = try Checkout.git(repo, ["worktree", "add", "--detach", linked.path, "HEAD"])
        let detached = try Checkout.open(linked, storage: sandbox)
        XCTAssertEqual(detached.branch, try Checkout.git(repo, ["rev-parse", "HEAD"]))
        _ = try Checkout.git(repo, ["switch", "-c", "different"])
        XCTAssertNoThrow(try detached.checkSelection())
        do {
            _ = try await bridge.create(title: "Wrong branch")
            XCTFail("Stale checkout accepted mutation")
        } catch {}
        do {
            _ = try await bridge.documents(commit)
            XCTFail("Stale checkout returned a document")
        } catch {}
        do {
            _ = try await bridge.timeline(.refresh(.editor))
            XCTFail("Stale checkout returned activity")
        } catch {}
        _ = try Checkout.git(repo, ["switch", "main"])
        XCTAssertThrowsError(try checkout.checkSelection())
        let reopened = try Checkout.open(repo, storage: sandbox)
        XCTAssertNoThrow(try reopened.checkSelection())
        _ = try Checkout.git(linked, ["switch", "-c", "linked-branch"])
        XCTAssertThrowsError(try detached.checkSelection())
        XCTAssertNoThrow(try reopened.checkSelection())
    }

    func testMembershipReadRequiresOriginalLoginAndValidatedSelection() throws {
        typealias Object = [String: Any]
        var operations: [String] = []
        var changeSelection = false
        func call(_ input: Data) throws -> Data {
            let request = try XCTUnwrap(JSONSerialization.jsonObject(with: input) as? Object)
            let data = try XCTUnwrap(request["data"] as? Object)
            if request["kind"] as? String == "bind_workspace" {
                operations.append("bind")
                let binding: Object = [
                    "window": try XCTUnwrap(data["window"] as? String), "version": 1,
                    "generation": "first", "workspace": "test", "membership_revision": "v1",
                    "contributor": ["contributor_id": "member"]
                ]
                return try JSONSerialization.data(withJSONObject: binding)
            }
            var binding = try XCTUnwrap(data["binding"] as? Object)
            let operation = try XCTUnwrap((data["operation"] as? Object)?["kind"] as? String)
            operations.append(operation)
            var result: Any = NSNull()
            if operation == "snapshot" {
                let member: Object = [
                    "revision": "v1",
                    "value": ["contributor_id": "member", "status": "active", "role": "viewer"]
                ]
                let snapshot: Object = [
                    "workspace": ["value": ["id": "test", "name": "Example"]], "memberships": [member]
                ]
                result = snapshot
            } else if operation == "validate", changeSelection {
                binding["generation"] = "different"
            }
            return try JSONSerialization.data(withJSONObject: ["binding": binding, "result": result])
        }

        let login = WorkspaceLogin.generation
        let access = try WorkspaceLogin.access(for: login, call: call)
        XCTAssertEqual(access.workspace, "Example")
        XCTAssertEqual(access.role, "Viewer")
        XCTAssertEqual(operations, ["bind", "snapshot", "validate", "close"])
        changeSelection = true
        operations = []
        XCTAssertThrowsError(try WorkspaceLogin.access(for: login, call: call))
        XCTAssertEqual(operations, ["bind", "snapshot", "validate", "close"])

        // Even failed cleanup followed by an identical login must retire queued requests.
        XCTAssertFalse(WorkspaceLogin.replace { false })
        XCTAssertTrue(WorkspaceLogin.replace { true })
        operations = []
        XCTAssertThrowsError(try WorkspaceLogin.access(for: login, call: call)) { error in
            XCTAssertTrue(error is CancellationError)
        }
        XCTAssertTrue(operations.isEmpty)
    }
}
