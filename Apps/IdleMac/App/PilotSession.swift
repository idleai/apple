import AppKit
import Combine
import CoreFoundation
import Foundation

struct PilotConfiguration: Equatable {
    static let key = "IdleEntraPilot"
    let tenantID: String
    let clientID: String
    var authority: String { "https://login.microsoftonline.com/\(tenantID)" }
    var issuer: String { "\(authority)/v2.0" }

    static var enabled: Bool { UserDefaults.standard.objectIsForced(forKey: key) }

    static var managed: Self? {
        guard enabled else { return nil }
        return Self(managed: UserDefaults.standard.dictionary(forKey: key) as? [String: String])
    }

    init?(managed: [String: String]?) {
        guard let managed, managed.count == 2,
            let tenant = UUID(uuidString: managed["TenantID"] ?? ""),
            let client = UUID(uuidString: managed["ClientID"] ?? "")
        else { return nil }
        tenantID = tenant.uuidString.lowercased()
        clientID = client.uuidString.lowercased()
    }

    struct Identity {
        let subject: String
        let deadline: Date
    }

    // Accept only the tenant profile from a successful interactive MSAL exchange.
    func identity(_ claims: [String: Any], now: Date) -> Identity? {
        func date(_ key: String) -> Date? {
            guard let number = claims[key] as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
                let seconds = claims[key] as? Int, seconds > 0
            else { return nil }
            return Date(timeIntervalSince1970: Double(seconds))
        }
        guard claims["tid"] as? String == tenantID, claims["aud"] as? String == clientID,
            claims["iss"] as? String == issuer, let subject = claims["sub"] as? String,
            (1...255).contains(subject.utf8.count), subject.utf8.allSatisfy({ (33...126).contains($0) }),
            let issued = date("iat"), issued <= now, let validFrom = date("nbf"), validFrom <= now,
            let expiry = date("exp"), expiry > now
        else { return nil }
        return Identity(subject: subject, deadline: min(expiry, now.addingTimeInterval(15 * 60)))
    }
}

enum PilotResult {
    case success([String: Any])
    case cancelled
    case failed
}

@MainActor
protocol PilotAdapter: AnyObject {
    func acquire(from presenter: NSViewController, _ completion: @escaping (PilotResult) -> Void)
    func cancel()
    func clear() -> Bool
}

@MainActor
final class PilotSession: ObservableObject {
    enum Phase: Equatable {
        case local, unavailable, signedOut, signingIn, cancelling, denied, failed, cleanupFailed, expired
        case signedIn(Date)
    }

    @Published var showingAccount = false
    @Published private(set) var phase: Phase
    private let config: PilotConfiguration?
    private let adapter: PilotAdapter?
    typealias Verified = @MainActor (
        _ tenantID: String, _ clientID: String, _ issuer: String, _ subject: String, _ expiresAtMilliseconds: UInt64
    ) -> Bool
    private let onVerified: Verified
    private let onEnd: @MainActor () -> Void
    private let now: () -> Date
    private var expiry: Task<Void, Never>?
    private var pending: UUID?
    private var invalidated = false

    init(
        config: PilotConfiguration?, adapter: PilotAdapter?,
        enabled: Bool = true, onVerified: @escaping Verified,
        onEnd: @escaping @MainActor () -> Void, now: @escaping () -> Date = Date.init
    ) {
        self.config = config
        self.adapter = adapter
        self.onVerified = onVerified
        self.onEnd = onEnd
        self.now = now
        phase = enabled ? (config == nil || adapter == nil ? .unavailable : .signedOut) : .local
    }

    func signIn(from presenter: NSViewController) {
        guard let adapter, pending == nil else { return }
        switch phase {
        case .signedOut, .expired, .denied, .failed: break
        default: return
        }
        let request = UUID()
        pending = request
        phase = .signingIn
        adapter.acquire(from: presenter) { [weak self] result in
            guard let self, pending == request else { return }
            pending = nil
            guard phase == .signingIn else {
                close(.signedOut)
                return
            }
            switch result {
            case .cancelled: close(.signedOut)
            case .failed: close(.failed)
            case .success(let claims): admit(claims)
            }
        }
    }

    private func admit(_ claims: [String: Any]) {
        let received = now()
        guard let config, let identity = config.identity(claims, now: received) else {
            close(.failed)
            return
        }
        let deadline = identity.deadline
        guard onVerified(config.tenantID, config.clientID, config.issuer, identity.subject,
                         UInt64(deadline.timeIntervalSince1970 * 1000))
        else {
            close(.denied)
            return
        }
        let interval = deadline.timeIntervalSince(now())
        guard interval > 0 else {
            close(.expired)
            return
        }
        phase = .signedIn(deadline)
        expiry = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(interval)) } catch { return }
            guard !Task.isCancelled else { return }
            self?.close(.expired)
        }
    }

    func recheck(config current: PilotConfiguration?, at date: Date) {
        guard let config, !invalidated, phase != .local, phase != .unavailable else { return }
        if current != config {
            invalidated = true
            if pending != nil {
                phase = .unavailable
                adapter?.cancel()
            } else {
                close(.unavailable)
            }
        } else if case .signedIn(let deadline) = phase, date >= deadline {
            close(.expired)
        }
    }

    func signOut() {
        switch phase {
        case .signingIn:
            // Keep the browser request reserved until MSAL finishes, even after cancellation.
            phase = .cancelling
            adapter?.cancel()
        case .signedIn, .cleanupFailed: close(.signedOut)
        default: break
        }
    }

    private func close(_ next: Phase) {
        expiry?.cancel()
        expiry = nil
        if phase != .cleanupFailed { onEnd() }
        if adapter?.clear() == false {
            phase = .cleanupFailed
        } else {
            phase = invalidated ? .unavailable : next
        }
    }
}
