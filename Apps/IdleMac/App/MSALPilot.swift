import AppKit
import MSAL
import Security

extension PilotSession {
    static func live() -> PilotSession {
        let enabled = PilotConfiguration.enabled
            && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil
        let config = enabled ? PilotConfiguration.managed : nil
        return PilotSession(
            config: config, adapter: config.flatMap { MSALPilot(config: $0) },
            enabled: enabled, onVerified: pilotVerified, onEnd: pilotEnded)
    }
}

@MainActor
private final class MSALPilot: PilotAdapter {
    private let config: PilotConfiguration
    private let application: MSALPublicClientApplication

    init?(config: PilotConfiguration) {
        guard let bundleID = Bundle.main.bundleIdentifier,
            let url = URL(string: config.authority),
            let authority = try? MSALAADAuthority(url: url),
            Self.signedForBundle(bundleID)
        else { return nil }
        MSALGlobalConfig.brokerAvailability = .none
        let settings = MSALPublicClientApplicationConfig(
            clientId: config.clientID, redirectUri: "msauth.\(bundleID)://auth", authority: authority)
        settings.cacheConfig.keychainSharingGroup = bundleID
        settings.extendedLifetimeEnabled = false
        guard let application = try? MSALPublicClientApplication(configuration: settings) else { return nil }
        self.config = config
        self.application = application
    }

    // The normal local ad hoc build must never initiate an enterprise sign-in.
    private static func signedForBundle(_ id: String) -> Bool {
        var code: SecCode?
        var requirement: SecRequirement?
        let rule = "anchor apple generic and identifier \"\(id)\""
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
            SecRequirementCreateWithString(rule as CFString, [], &requirement) == errSecSuccess, let requirement
        else { return false }
        return SecCodeCheckValidity(code, [], requirement) == errSecSuccess
    }

    func acquire(from presenter: NSViewController, _ completion: @escaping (PilotResult) -> Void) {
        guard config == PilotConfiguration.managed, presenter.view.window != nil, clear() else {
            completion(.failed)
            return
        }
        // ASWebAuthenticationSession owns the macOS callback. Never consume a URL as an identity.
        let web = MSALWebviewParameters(authPresentationViewController: presenter)
        web.webviewType = .authenticationSession
        web.prefersEphemeralWebBrowserSession = true
        // MSAL adds openid, profile and offline_access itself. No resource scopes.
        let parameters = MSALInteractiveTokenParameters(scopes: [], webviewParameters: web)
        parameters.promptType = .login
        application.acquireToken(with: parameters) { [config] result, error in
            DispatchQueue.main.async {
                if let error = error as NSError? {
                    let cancelled = error.domain == MSALErrorDomain && error.code == MSALError.userCanceled.rawValue
                    completion(cancelled ? .cancelled : .failed)
                    return
                }
                guard config == PilotConfiguration.managed, let result, !result.extendedLifeTimeToken,
                    result.tenantProfile.tenantId == config.tenantID, let claims = result.tenantProfile.claims
                else {
                    completion(.failed)
                    return
                }
                completion(.success(claims))
            }
        }
    }

    func cancel() {
        _ = MSALPublicClientApplication.cancelCurrentWebAuthSession()
    }

    func clear() -> Bool {
        do {
            // Dedicated client and app-private Keychain. Also clear leftovers after an interrupted exit.
            for account in try application.allAccounts() {
                try application.remove(account)
            }
            return true
        } catch {
            return false
        }
    }
}
