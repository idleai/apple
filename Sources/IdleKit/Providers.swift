import CryptoKit
import Foundation

public struct AgentProfile: Identifiable, Hashable {
    public let name, command: String
    public let flags: [String]
    public var id: String { command }
    public static let all = [
        AgentProfile(name: "Claude Code", command: "claude-agent-acp", flags: []),
        AgentProfile(name: "Codex", command: "codex-acp", flags: []),
        AgentProfile(name: "OpenCode", command: "opencode", flags: ["acp"]),
        AgentProfile(name: "Antigravity CLI", command: "agy", flags: ["acp"]),
        AgentProfile(name: "GitHub Copilot CLI", command: "copilot", flags: ["--acp", "--stdio"]),
        AgentProfile(name: "Gemini CLI", command: "gemini", flags: ["--acp"]),
        AgentProfile(name: "Pi", command: "pi-acp", flags: []),
        AgentProfile(name: "Cursor CLI", command: "agent", flags: ["acp"]),
    ]
    static var search: [String] {
        [
            "/opt/homebrew/bin", "/usr/local/bin", NSHomeDirectory() + "/.local/bin",
            NSHomeDirectory() + "/.cargo/bin",
        ]
            + (ProcessInfo.processInfo.environment["PATH"] ?? "").split(separator: ":").map(String.init).filter {
                $0.hasPrefix("/")
            }
    }
    public var installed: String? {
        for dir in Self.search {
            for bin in command == "agent" ? ["agent", "cursor-agent"] : [command] {
                let path = (dir as NSString).appendingPathComponent(bin)
                if FileManager.default.isExecutableFile(atPath: path) { return path }
            }
        }
        return nil
    }
}

public struct Provider: Codable, Hashable {
    public var executable: String = ""
    public var profile: String = ""
    public var port = "11434"
    public var model = ""
    public init() {}
    public var agent: AgentProfile? { AgentProfile.all.first { $0.command == profile } }
    public var label: String { agent?.name ?? model }
    public var valid: Bool {
        if !profile.isEmpty {
            return agent != nil && executable.hasPrefix("/")
                && FileManager.default.isExecutableFile(atPath: executable)
        }
        return UInt16(port) ?? 0 > 0 && !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private func chat(_ messages: [[String: String]]) async throws -> String {
        guard valid, profile.isEmpty, let endpoint = URL(string: "http://127.0.0.1:\(port)/v1/chat/completions")
        else {
            throw IdleError("Choose a local port and model.")
        }
        var request = URLRequest(url: endpoint, timeoutInterval: 120)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "model": model, "messages": messages, "stream": false,
        ])
        let session = URLSession(configuration: .ephemeral, delegate: NoRedirect(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (data, reply) = try await session.data(for: request)
        guard let http = reply as? HTTPURLResponse, http.statusCode == 200 else {
            throw IdleError("The local server rejected the request. Check the model and port.")
        }
        struct Answer: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable { let content: String }
                let message: Message
            }
            let choices: [Choice]
        }
        guard let result = try JSONDecoder().decode(Answer.self, from: data).choices.first?.message.content,
            !result.isEmpty
        else {
            throw IdleError("The model returned no message.")
        }
        return result
    }

    public func test() async throws -> String {
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: temp, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: temp) }
        return try await answer(
            "Reply with the word Ready.", past: [], folder: temp, resume: nil, update: { _ in })
    }

    public func answer(
        _ prompt: String, past: [[String: String]], folder: URL, resume: URL?,
        update: @escaping @Sendable (String) -> Void
    ) async throws -> String {
        guard valid else { throw IdleError("The tested provider is no longer available.") }
        guard let agent else { return try await chat(past + [["role": "user", "content": prompt]]) }
        let client = AgentClient()
        return try await withTaskCancellationHandler {
            try await Task.detached {
                try client.run(
                    path: executable, flags: agent.flags, cwd: folder, prompt: prompt, resume: resume,
                    update: update)
            }.value
        } onCancel: {
            client.stop()
        }
    }
}

private final class NoRedirect: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

/// ACP v1 over private pipes. An installed agent owns its own sign-in and tools.
/// Client-side file and terminal access stay off. An unanswered permission is cancelled.
private final class AgentClient: @unchecked Sendable {
    typealias Object = [String: Any]
    let task = Process(), input = Pipe(), output = Pipe()
    let lock = NSLock()
    private var stopped = false
    private var buffer = Data()
    private var active: String?
    private var partial = ""
    func stop() {
        lock.lock()
        defer { lock.unlock() }
        stopped = true
        if task.isRunning { task.terminate() }
    }

    private func write(_ message: Object) throws {
        var data = try JSONSerialization.data(withJSONObject: message)
        data.append(10)
        try input.fileHandleForWriting.write(contentsOf: data)
    }

    private func receive() throws -> Object {
        while true {
            if let i = buffer.firstIndex(of: 10) {
                let line = buffer.prefix(upTo: i)
                buffer.removeSubrange(...i)
                if line.isEmpty { continue }
                guard let message = try JSONSerialization.jsonObject(with: line) as? Object else {
                    throw IdleError("Invalid agent response.")
                }
                return message
            }
            let bytes = output.fileHandleForReading.availableData
            guard !bytes.isEmpty else {
                throw IdleError("The agent disconnected. Check its ACP command and sign-in.")
            }
            guard buffer.count + bytes.count <= 8 * 1024 * 1024 else {
                throw IdleError("The agent sent an oversized message.")
            }
            buffer.append(bytes)
        }
    }

    private func request(_ id: Int, _ method: String, _ params: Object, update: (String) -> Void) throws -> Object
    {
        try write(["jsonrpc": "2.0", "id": id, "method": method, "params": params])
        while true {
            let message = try receive()
            if let event = message["method"] as? String {
                if let requestID = message["id"] {
                    if event == "session/request_permission" {
                        try write([
                            "jsonrpc": "2.0", "id": requestID, "result": ["outcome": ["outcome": "cancelled"]],
                        ])
                        update("The agent requested permission. Access was declined.")
                    } else {
                        try write([
                            "jsonrpc": "2.0", "id": requestID,
                            "error": ["code": -32601, "message": "Unsupported client method"],
                        ])
                    }
                } else if event == "session/update", method == "session/prompt",
                    let body = message["params"] as? Object, body["sessionId"] as? String == active,
                    let change = body["update"] as? Object
                {
                    if change["sessionUpdate"] as? String == "agent_message_chunk",
                        let content = change["content"] as? Object, let chunk = content["text"] as? String
                    {
                        guard partial.utf8.count + chunk.utf8.count < 4 * 1024 * 1024 else {
                            throw IdleError("The agent response exceeded 4 MiB.")
                        }
                        partial += chunk
                        update(partial)
                    } else if change["sessionUpdate"] as? String == "tool_call",
                        let title = change["title"] as? String
                    {
                        update(title)
                    }
                }
                continue
            }
            guard message["id"] as? Int == id else {
                throw IdleError("The agent returned a mismatched request ID.")
            }
            if let failure = message["error"] as? Object {
                throw IdleError(
                    "ACP \(method) failed (\(failure["code"] as? Int ?? -1)). Check the agent’s login and session support."
                )
            }
            guard let result = message["result"] as? Object else { throw IdleError("Missing ACP result.") }
            return result
        }
    }

    func run(
        path: String, flags: [String], cwd: URL, prompt: String, resume: URL?, update: @escaping (String) -> Void
    ) throws -> String {
        task.executableURL = URL(fileURLWithPath: path)
        task.arguments = flags
        task.currentDirectoryURL = cwd
        task.standardInput = input
        task.standardOutput = output
        task.standardError = FileHandle.nullDevice
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = AgentProfile.search.joined(separator: ":")
        task.environment = environment
        lock.lock()
        if stopped {
            lock.unlock()
            throw CancellationError()
        }
        do { try task.run() } catch {
            lock.unlock()
            throw error
        }
        lock.unlock()
        defer {
            try? input.fileHandleForWriting.close()
            stop()
        }
        let timeout = DispatchWorkItem { [weak self] in self?.stop() }
        DispatchQueue.global().asyncAfter(deadline: .now() + (resume == nil ? 45 : 900), execute: timeout)
        defer { timeout.cancel() }
        let hello = try request(
            1, "initialize",
            [
                "protocolVersion": 1, "clientCapabilities": Object(),
                "clientInfo": ["name": "idle", "version": "0.0.1"],
            ], update: update)
        guard hello["protocolVersion"] as? Int == 1 else {
            throw IdleError("This agent requires another ACP version.")
        }
        var params: Object = ["cwd": cwd.path, "mcpServers": []]
        if let resume, FileManager.default.fileExists(atPath: resume.path) {
            guard (hello["agentCapabilities"] as? Object)?["loadSession"] as? Bool == true else {
                throw IdleError("This agent cannot reopen the session. Create a new conversation.")
            }
            let id = try String(contentsOf: resume, encoding: .utf8)
            params["sessionId"] = id
            _ = try request(2, "session/load", params, update: update)
            active = id
        } else {
            let created = try request(2, "session/new", params, update: update)
            guard let id = created["sessionId"] as? String, !id.isEmpty else {
                throw IdleError("The agent returned no session ID.")
            }
            if let resume { try Data(id.utf8).write(to: resume, options: .withoutOverwriting) }
            active = id
        }
        guard let active else { throw IdleError("The agent did not open a session.") }
        let result = try request(
            3, "session/prompt", ["sessionId": active, "prompt": [["type": "text", "text": prompt]]],
            update: update)
        guard result["stopReason"] as? String == "end_turn", !partial.isEmpty else {
            throw IdleError("The agent stopped before returning an answer.")
        }
        return partial
    }
}
