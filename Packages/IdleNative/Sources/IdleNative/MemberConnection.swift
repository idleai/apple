import AppCoreBindings
import Foundation

/// A dedicated in-process adapter. Workspace requests cannot install an account.
public enum MemberConnection {
    public static func begin(
        directory: URL, tenant: String, client: String, issuer: String, subject: String, expires: UInt64
    ) throws -> Bool {
        try beginPilot(
            root: directory.path, tenant: tenant, client: client, issuer: issuer, subject: subject, expires: expires)
    }

    public static func end() throws -> Bool {
        try endPilot()
    }

    public static func call(_ request: Data) throws -> Data {
        try pilotMember(input: request)
    }
}
