import AppCoreBindings
import AppTypes
import CryptoKit
import Foundation

public struct IdleError: LocalizedError {
    public let errorDescription: String?
    public init(_ message: String) { errorDescription = message }
}

public struct Document: Codable, Hashable {
    public let name: String
    public let text: String
    public init(_ name: String, _ text: String) {
        self.name = name
        self.text = text
    }
}

public struct Checkout: Hashable {
    public let folder: URL
    public let branch: String
    public let id: String
    public let directory: URL
    public let host: URL
    public init(folder: URL, branch: String, storage: URL, host: URL) {
        let root = folder.standardizedFileURL.resolvingSymlinksInPath()
        self.folder = root
        self.branch = branch
        self.host = host
        id = SHA256.hash(data: Data((root.path + "\0" + branch).utf8)).map { String(format: "%02x", $0) }.joined()
        directory = storage.appendingPathComponent(id, isDirectory: true)
    }

    public static func open(_ url: URL, storage: URL? = nil, host: URL? = nil) throws -> Checkout {
        let store =
            try storage
            ?? FileManager.default.url(
                for: .applicationSupportDirectory, in: .userDomainMask,
                appropriateFor: nil, create: true
            ).appendingPathComponent("ai.idle.mac/Workspaces")
        let executable = host ?? Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/idle-mac-host")
        guard FileManager.default.isExecutableFile(atPath: executable.path) else {
            throw IdleError("The Idle host is missing. Rebuild the app bundle.")
        }
        let name = try? git(url, ["symbolic-ref", "--quiet", "--short", "HEAD"])
        let branch = name ?? (try? git(url, ["rev-parse", "--verify", "HEAD"])) ?? ""
        let result = Checkout(folder: url, branch: branch, storage: store, host: executable)
        try FileManager.default.createDirectory(
            at: result.directory, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        return result
    }

    public static func git(_ url: URL, _ args: [String]) throws -> String {
        let output = try run(URL(fileURLWithPath: "/usr/bin/git"), ["-C", url.path] + args)
        return String(decoding: output, as: UTF8.self).trimmingCharacters(in: .newlines)
    }

    public func checkBranch() throws {
        let actual =
            (try? Self.git(folder, ["symbolic-ref", "--quiet", "--short", "HEAD"]))
            ?? (try? Self.git(folder, ["rev-parse", "--verify", "HEAD"])) ?? ""
        guard actual == branch else {
            throw IdleError("This checkout changed branches. Reopen the folder before continuing.")
        }
    }
}

public func run(_ executable: URL, _ arguments: [String], input: Data = Data()) throws -> Data {
    let task = Process()
    let output = Pipe()
    let source = Pipe()
    let errors = Pipe()
    task.executableURL = executable
    task.arguments = arguments
    task.standardInput = source
    task.standardOutput = output
    task.standardError = errors
    let exited = DispatchSemaphore(value: 0)
    task.terminationHandler = { _ in exited.signal() }
    try task.run()
    let group = DispatchGroup()
    group.enter()
    let log = DataBox()
    DispatchQueue.global().async {
        log.bytes = errors.fileHandleForReading.readDataToEndOfFile()
        group.leave()
    }
    do {
        try source.fileHandleForWriting.write(contentsOf: input)
        try source.fileHandleForWriting.close()
    } catch {
        try? source.fileHandleForWriting.close()
        if task.isRunning { task.terminate() }
        throw error
    }
    let data = output.fileHandleForReading.readDataToEndOfFile()
    exited.wait()
    group.wait()
    guard task.terminationStatus == 0 else {
        let reason = String(decoding: log.bytes.prefix(2048), as: UTF8.self).trimmingCharacters(
            in: .whitespacesAndNewlines)
        throw IdleError(
            reason.isEmpty
                ? "\(executable.lastPathComponent) exited with status \(task.terminationStatus)" : reason)
    }
    return data
}

private final class DataBox { var bytes = Data() }

public struct ResultMessage: Codable, Equatable {
    public let session, request, text: String
    public let outcome: Outcome
    public enum Outcome: String, Codable {
        case succeeded = "Succeeded"
        case failed = "Failed"
        case cancelled = "Cancelled"
    }
    public init(session: String, request: String, text: String, outcome: Outcome) {
        self.session = session
        self.request = request
        self.text = text
        self.outcome = outcome
    }
}

/// Serializes one window's continuations, including follow-up effects and the long-lived watch.
public actor Bridge {
    public nonisolated let checkout: Checkout
    private let core = AppCore()
    private var watch: UInt32?
    private var connected = false

    public init(_ checkout: Checkout) throws {
        self.checkout = checkout
        guard core.protocolVersion() == 15 else {
            throw IdleError("Incompatible Idle core. Regenerate the Swift bindings.")
        }
    }

    private func host(_ name: String, _ data: Data) throws -> Data {
        try run(
            checkout.host,
            [name, checkout.directory.path, checkout.folder.path, connected ? "connected" : "offline"], input: data
        )
    }

    private func workspace(_ operation: WorkspaceOperation) throws -> Data {
        let id = checkout.id
        let info = WorkspaceInfo(
            id: id, name: checkout.folder.lastPathComponent, chain: id, revision: 1, mode: .standalone,
            repositories: [RepositoryInfo(id: id, name: checkout.folder.lastPathComponent, remote: nil)])
        let answer: WorkspaceResult
        switch operation {
        case .list: answer = .directory([info])
        case .snapshot(let key, .standalone) where key == id:
            let member = MemberInfo(
                contributorId: "owner", displayName: NSFullUserName(), revision: 1, role: .owner, status: .active)
            answer = .snapshot(
                WorkspaceSnapshot(workspace: info, members: [member], hostIds: ["mac"], providerIds: ["local"]))
        case .presence(let key, .standalone) where key == id:
            answer = .presence(
                PresenceSnapshot(workspaceId: id, asOfMs: UInt64(Date().timeIntervalSince1970 * 1000), entries: [])
            )
        default: throw IdleError("The workspace request belongs to another host.")
        }
        return try Data(WorkspaceResponse.ok(answer).bincodeSerialize())
    }

    private func consume(_ first: Data) throws {
        var queue = try EffectBatch.bincodeDeserialize(input: Array(first)).requests
        while let request = queue.popLast() {
            try Task.checkCancellation()
            let response: Data
            switch request.effect {
            case .render: continue
            case .hostInfo:
                response = try Data(
                    HostInfoResponse.ok(HostInfo(name: "This Mac", version: "0.0.1")).bincodeSerialize())
            case .workspace(let op): response = try workspace(op)
            case .history(let query):
                do { response = try host("history", Data(query.bincodeSerialize())) } catch {
                    response = try Data(
                        QueryResponse.err(EffectError(message: error.localizedDescription)).bincodeSerialize())
                }
            case .session(let op):
                if case .watch = op.action {
                    watch = request.id
                    continue
                }
                do { response = try host("session", Data(op.bincodeSerialize())) } catch {
                    let failure = SessionError(
                        code: .unavailable, message: error.localizedDescription, retry: .queryStatus)
                    response = try Data(SessionResponse.err(failure).bincodeSerialize())
                }
            default: throw IdleError("The local host cannot handle this operation.")
            }
            let batch = try core.handleResponse(id: request.id, response: response)
            queue.append(contentsOf: try EffectBatch.bincodeDeserialize(input: Array(batch)).requests)
        }
    }

    private func dispatch(_ event: AppTypes.Event) throws {
        try consume(core.processEvent(event: Data(event.bincodeSerialize())))
    }

    private func read() throws -> ViewModel {
        let model = try ViewModel.bincodeDeserialize(input: Array(core.view()))
        if case .failed(let error) = model.sessions.load { throw IdleError(error.message) }
        if let error = model.sessions.actionError { throw IdleError(error.message) }
        return model
    }

    public func open(connected: Bool, selected: String? = nil) throws -> ViewModel {
        self.connected = connected
        try dispatch(.start)
        try dispatch(.workspace(.load))
        try dispatch(.workspace(.selectWorkspace(checkout.id)))
        try dispatch(
            .sessions(
                .connect(
                    SessionContext(
                        provider: "local", workspaceId: checkout.id, contributorId: "owner",
                        chain: checkout.id, mode: .standalone))))
        if let selected, try read().sessions.sessions.contains(where: { $0.session.id == selected }) {
            try dispatch(.sessions(.select(selected)))
        }
        try dispatch(.history(.timeline(.load(.editor))))
        return try read()
    }

    public func refresh(connected: Bool? = nil) throws -> ViewModel {
        if let connected { self.connected = connected }
        if let id = watch {
            watch = nil
            try consume(
                core.handleResponse(
                    id: id, response: Data(SessionResponse.ok(.snapshotRequired).bincodeSerialize())))
        } else {
            try dispatch(.sessions(.refresh))
        }
        try dispatch(.history(.timeline(.refresh(.editor))))
        return try read()
    }

    public func importArchive(_ source: URL) throws -> ViewModel {
        try checkout.checkBranch()
        _ = try host("import", JSONEncoder().encode(source.path))
        return try refresh()
    }

    public func select(_ session: String?) throws -> ViewModel {
        try dispatch(.sessions(.select(session)))
        return try read()
    }

    public func timeline(_ event: TimelineEvent) throws -> ViewModel {
        try dispatch(.history(.timeline(event)))
        return try read()
    }

    private func mutate(_ action: SessionEvent, _ id: String) throws -> SessionMutationState {
        try checkout.checkBranch()
        try dispatch(.sessions(action))
        guard let mutation = try read().sessions.mutations.first(where: { $0.request.mutation.requestId == id })
        else {
            throw IdleError("Request was not registered.")
        }
        if case .failed(let error) = mutation.state { throw IdleError(error.message) }
        return mutation.state
    }

    public func create(title: String, parent: String? = nil) throws -> ViewModel {
        let key = Self.newID()
        let draft = SessionDraft(title: title, hostId: "mac", parent: parent)
        guard case .created(let session) = try mutate(.create(id: key, draft: draft), key.requestId) else {
            throw IdleError("The session was not confirmed.")
        }
        _ = try refresh()
        return try select(session.id)
    }

    public static func newID() -> SessionMutationId {
        SessionMutationId(
            requestId: UUID().uuidString, expiresAtMs: UInt64((Date().timeIntervalSince1970 + 300) * 1000))
    }

    public func submit(_ text: String, to session: String, key: SessionMutationId) throws -> ViewModel {
        let state = try read().sessions
        guard connected, state.selected == session,
            !state.prompts.contains(where: { $0.input.request.requestId == key.requestId })
        else {
            throw IdleError("Check the selected session, request and provider.")
        }
        guard case .runtimeReported = try mutate(.submit(id: key, text: text), key.requestId) else {
            throw IdleError("Delivery is uncertain. Refresh before sending again.")
        }
        return try read()
    }

    public func finish(_ result: ResultMessage) throws -> ViewModel {
        _ = try host("finish", JSONEncoder().encode(result))
        return try refresh()
    }

    public func documents(_ row: TimelineRow, target: OpenTarget? = nil) throws -> [Document] {
        let query = Query(chain: checkout.id, action: .openAt(address: row.address, target: target ?? row.open))
        return try JSONDecoder().decode([Document].self, from: host("document", Data(query.bincodeSerialize())))
    }
}
