import CryptoKit
import Foundation
import IdleNative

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
    let head: Head?

    public init(folder: URL, branch: String, storage: URL) {
        self.init(folder: folder, branch: branch, storage: storage, head: nil)
    }

    init(folder: URL, branch: String, storage: URL, head: Head?) {
        self.head = head
        let root = folder.standardizedFileURL.resolvingSymlinksInPath()
        self.folder = root
        self.branch = branch
        id = SHA256.hash(data: Data((root.path + "\0" + branch).utf8)).map { String(format: "%02x", $0) }.joined()
        directory = storage.appendingPathComponent(id, isDirectory: true)
    }

    func perform(_ command: String, input: Data, connected: Bool = false) throws -> Data {
        try NativeCore.perform(command, storage: directory, checkout: folder, connected: connected, input: input)
    }
}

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
    private let core: NativeCore
    private var watch: UInt32?
    private var connected = false

    public init(_ checkout: Checkout) throws {
        self.checkout = checkout
        core = try NativeCore()
    }

    private func host(_ name: String, _ data: Data) throws -> Data {
        try checkout.perform(name, input: data, connected: connected)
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

    private func consume(_ first: EffectBatch) throws {
        var queue = first.requests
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
            queue.append(contentsOf: try core.reply(to: request.id, with: response).requests)
        }
    }

    private func dispatch(_ event: IdleNative.Event) throws {
        try checkout.checkSelection()
        try consume(core.send(event))
    }

    private func read() throws -> ViewModel {
        let model = try core.read()
        try checkout.checkSelection()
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
        try checkout.checkSelection()
        if let connected { self.connected = connected }
        if let id = watch {
            watch = nil
            try consume(
                core.reply(
                    to: id, with: Data(SessionResponse.ok(.snapshotRequired).bincodeSerialize())))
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
        try checkout.checkSelection()
        let query = Query(chain: checkout.id, action: .openAt(address: row.address, target: target ?? row.open))
        let data = try host("document", Data(query.bincodeSerialize()))
        let documents = try JSONDecoder().decode([Document].self, from: data)
        try checkout.checkSelection()
        return documents
    }
}
