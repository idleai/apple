import Foundation
import IdleKit
import OSLog

@MainActor
func pilotVerified(
    _ tenantID: String, _ clientID: String, _ issuer: String, _ subject: String, _ expiresAtMilliseconds: UInt64
) -> Bool {
    guard let current = PilotConfiguration.managed, current.tenantID == tenantID, current.clientID == clientID,
        current.issuer == issuer, let directory = FileManager.default.urls(
            for: .applicationSupportDirectory, in: .userDomainMask
        ).first
    else { return false }
    return WorkspaceLogin.begin(
        directory: directory.appendingPathComponent("Idle/Pilot", isDirectory: true),
        tenant: tenantID, client: clientID, issuer: issuer, subject: subject, expires: expiresAtMilliseconds)
}

@MainActor
func pilotEnded() {
    if !WorkspaceLogin.end() {
        Logger(subsystem: "ai.idle.mac", category: "Workspace").error("Check workspace audit delivery.")
    }
}
