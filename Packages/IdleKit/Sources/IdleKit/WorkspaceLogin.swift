import Foundation
import IdleNative

/// Member operations always use the signed-in authority. Local editing remains independent.
public enum WorkspaceLogin {
    // Serialize each native command with account replacement. Reading the display
    // generation must never wait for a host snapshot on the main thread.
    private static let connection = NSLock()
    private static let state = NSLock()
    private static var current = UUID()
    public static var generation: UUID { state.withLock { current } }

    static func replace(_ change: () -> Bool) -> Bool {
        connection.withLock {
            defer { state.withLock { current = UUID() } }
            return change()
        }
    }

    public static func begin(
        directory: URL, tenant: String, client: String, issuer: String, subject: String, expires: UInt64
    ) -> Bool {
        replace {
            (try? MemberConnection.begin(
                directory: directory, tenant: tenant, client: client, issuer: issuer, subject: subject,
                expires: expires
            )) == true
        }
    }

    public static func end() -> Bool {
        replace { (try? MemberConnection.end()) == true }
    }

    public struct Access: Equatable, Sendable {
        public let workspace: String
        public let role: String
    }

    /// Resolve current membership under a fresh selection for this account sheet.
    public static func access(for login: UUID = generation) throws -> Access {
        try access(for: login, call: MemberConnection.call)
    }

    static func access(for login: UUID = generation, call: (Data) throws -> Data) throws -> Access {
        let access = try resolve { input in
            try connection.withLock {
                guard login == generation else { throw CancellationError() }
                return try call(input)
            }
        }
        guard login == generation else { throw CancellationError() }
        return access
    }

    private static func resolve(call: (Data) throws -> Data) throws -> Access {
        typealias Object = [String: Any]
        let invalid = IdleError("Workspace access is unavailable.")
        func send(_ kind: String, data: Object) throws -> Object {
            let input = try JSONSerialization.data(withJSONObject: ["kind": kind, "data": data])
            guard let reply = try JSONSerialization.jsonObject(with: call(input)) as? Object else { throw invalid }
            return reply
        }
        let window = UUID().uuidString
        let binding = try send("bind_workspace", data: ["version": 1, "window": window])
        guard binding["window"] as? String == window, binding["version"] as? Int == 1,
            let selection = binding["generation"] as? String, !selection.isEmpty,
            let actor = (binding["contributor"] as? Object)?["contributor_id"] as? String,
            let revision = binding["membership_revision"] as? String,
            let workspace = binding["workspace"] as? String
        else { throw invalid }

        func bound(_ kind: String) throws -> Object {
            let reply = try send("bound", data: ["binding": binding, "operation": ["kind": kind]])
            guard let origin = reply["binding"] as? NSDictionary, origin.isEqual(to: binding) else { throw invalid }
            return reply
        }

        var needsClose = true
        defer { if needsClose { _ = try? bound("close") } }
        let reply = try bound("snapshot")
        guard let result = reply["result"] as? Object, let record = result["workspace"] as? Object,
            let value = record["value"] as? Object, value["id"] as? String == workspace,
            let name = value["name"] as? String, let memberships = result["memberships"] as? [Object],
            let member = memberships.first(where: { ($0["value"] as? Object)?["contributor_id"] as? String == actor }),
            member["revision"] as? String == revision, let details = member["value"] as? Object,
            details["status"] as? String == "active", let role = details["role"] as? String,
            let label = ["owner": "Owner", "admin": "Admin", "member": "Editor", "viewer": "Viewer"][role]
        else { throw invalid }
        guard try bound("validate")["result"] is NSNull else { throw invalid }
        needsClose = false
        guard try bound("close")["result"] is NSNull else { throw invalid }
        return Access(workspace: name, role: label)
    }
}
