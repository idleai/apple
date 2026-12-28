import AppTypes
import XCTest

@testable import IdleKit

final class ProviderTests: XCTestCase {
    func testLocalChatPreservesMessagesAndRejectsRedirects() async throws {
        let source = #"""
            import http.server, json
            class Handler(http.server.BaseHTTPRequestHandler):
                def log_message(self, *args): pass
                def do_POST(self):
                    assert self.path == "/v1/chat/completions"
                    req = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                    if req["model"] == "redirect":
                        self.send_response(307)
                        self.send_header("Location","/unexpected")
                        self.end_headers()
                        return
                    assert req["stream"] is False
                    reply = json.dumps({"choices":[{"message":{"content":json.dumps(req["messages"])}}]}).encode()
                    self.send_response(200)
                    self.send_header("Content-Type","application/json")
                    self.send_header("Content-Length",str(len(reply)))
                    self.end_headers()
                    self.wfile.write(reply)
            with http.server.HTTPServer(("127.0.0.1",0), Handler) as server:
                print(server.server_port,flush=True)
                server.timeout = 10
                for _ in range(2): server.handle_request()
            """#
        let worker = Process()
        let output = Pipe()
        worker.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        worker.arguments = ["-c", source]
        worker.standardOutput = output
        try worker.run()
        defer { if worker.isRunning { worker.terminate() } }
        var config = Provider()
        config.port = String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        config.model = "fixture"
        let past = [["role": "user", "content": "first"], ["role": "assistant", "content": "second"]]
        let prompt = "  follow up\n🐾\n"
        let reply = try await config.answer(
            prompt, past: past, folder: FileManager.default.temporaryDirectory, resume: nil, update: { _ in })
        let messages = try JSONDecoder().decode([[String: String]].self, from: Data(reply.utf8))
        XCTAssertEqual(messages, past + [["role": "user", "content": prompt]])
        config.model = "redirect"
        do {
            _ = try await config.test()
            XCTFail("Followed redirect")
        } catch { XCTAssertTrue(error.localizedDescription.contains("local server rejected")) }
    }

    func testLaunchLoadAndConversationWithoutExternalAccess() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let script = directory.appendingPathComponent("worker")
        let body = #"""
            #!/usr/bin/python3
            import sys, json
            def send(**params):
                print(json.dumps(dict(jsonrpc="2.0",**params)),flush=True)
            for line in sys.stdin:
                req = json.loads(line)
                i, params, method = req['id'], req['params'], req['method']
                if method == 'initialize':
                    assert params['protocolVersion'] == 1 and params['clientCapabilities'] == {}
                    send(id=i, result={"protocolVersion":1,"agentCapabilities":{"loadSession":True}})
                elif method in ('session/new','session/load'):
                    assert params["mcpServers"] == []
                    if method == 'session/load':
                        assert params['sessionId'] == 'native-test-42'
                    origin = method
                    send(id=i,result={"sessionId":"native-test-42"})
                elif method == 'session/prompt':
                    assert params["sessionId"] == "native-test-42"
                    send(method='session/request_permission',id=44,params={"sessionId":"native-test-42","options":[]})
                    decision=json.loads(sys.stdin.readline())
                    assert decision["result"]["outcome"]["outcome"] == "cancelled"
                    for chunk in [origin," ",params['prompt'][0]['text']]:
                        send(method="session/update",params={"sessionId":"native-test-42","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":chunk}}})
                    send(id=i,result={"stopReason":"end_turn"})
            """#
        try Data(body.utf8).write(to: script)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        var config = Provider()
        config.profile = "codex-acp"
        config.executable = script.path
        let check = try await config.test()
        XCTAssertEqual(check, "session/new Reply with the word Ready.")
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        let workspace = try Checkout.open(
            directory, storage: directory, host: root.appendingPathComponent("Native/target/debug/idle-mac-host"))
        let client = try Bridge(workspace)
        _ = try await client.open(connected: true)
        let created = try await client.create(title: "Local ACP round trip")
        let id = try XCTUnwrap(created.sessions.selected)
        let resume = workspace.directory.appendingPathComponent("native")
        for (index, content) in ["First message!\n", "Follow up 🐾"].enumerated() {
            let key = Bridge.newID()
            _ = try await client.submit(content, to: id, key: key)
            let reply = try await config.answer(
                content, past: [], folder: directory, resume: resume, update: { _ in })
            XCTAssertEqual(reply, (index == 0 ? "session/new " : "session/load ") + content)
            let final = try await client.finish(
                ResultMessage(session: id, request: key.requestId, text: reply, outcome: .succeeded))
            XCTAssertEqual(final.sessions.transcripts.count, index + 1)
        }
        let reloaded = try await Bridge(workspace).open(connected: false, selected: id)
        XCTAssertEqual(reloaded.sessions.transcripts.count, 2)
        XCTAssertEqual(reloaded.sessions.prompts.map(\.input.sessionId), [id, id])
        XCTAssertEqual(reloaded.sessions.transcripts.last?.text, "session/load Follow up 🐾")
    }
}
