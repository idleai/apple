import AppKit
import XCTest

@testable import IdleMac

@MainActor
final class PilotTests: XCTestCase {
    private let tenant = "aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"
    private let client = "bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb"
    private let start = Date(timeIntervalSince1970: 1_800_000_000)
    private var config: PilotConfiguration {
        PilotConfiguration(managed: ["TenantID": tenant, "ClientID": client])!
    }

    private var claims: [String: Any] {
        ["iss": "https://login.microsoftonline.com/\(tenant)/v2.0", "tid": tenant, "aud": client,
         "sub": "Case-Sensitive_1", "exp": 1_800_003_600, "nbf": 1_799_999_999, "iat": 1_799_999_999]
    }

    func testManagedValuesAndBundleCallback() {
        XCTAssertNil(PilotConfiguration(managed: nil))
        XCTAssertNil(PilotConfiguration(managed: ["TenantID": "common", "ClientID": client]))
        XCTAssertNil(PilotConfiguration(managed: ["TenantID": tenant, "ClientID": ""]))
        XCTAssertNil(PilotConfiguration(managed: ["TenantID": tenant, "ClientID": client, "Authority": "other"]))
        XCTAssertEqual(PilotConfiguration(managed: ["TenantID": tenant.uppercased(), "ClientID": client]), config)
        let bundle = Bundle.main
        let types = bundle.object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]]
        XCTAssertEqual(types?.first?["CFBundleURLSchemes"] as? [String], ["msauth.\(bundle.bundleIdentifier!)"])
    }

    func testRejectForeignMissingAmbiguousOrExpiredClaims() {
        let invalid: [(String, Any)] = [
            ("tid", client), ("iss", "https://login.microsoftonline.com/common/v2.0"),
            ("aud", tenant), ("aud", [client]), ("sub", ""), ("sub", " x "), ("sub", "a\0b"),
            ("exp", 1_800_000_000), ("exp", "1800000001"), ("nbf", 1_800_000_001), ("iat", true)
        ]
        for (key, value) in invalid {
            var altered = claims
            altered[key] = value
            XCTAssertNil(config.identity(altered, now: start), key)
        }
        var noSubject = claims
        noSubject["sub"] = nil
        noSubject["email"] = "someone@example.invalid"
        noSubject["oid"] = tenant
        XCTAssertNil(config.identity(noSubject, now: start))
    }

    func testDeadlineNeverOutlivesIDToken() {
        var short = claims
        short["exp"] = 1_800_000_001
        XCTAssertEqual(config.identity(short, now: start)?.deadline, start.addingTimeInterval(1))
    }

    func testLocalModeNeverStartsAuthenticationOrCallsTheBridge() {
        let adapter = FakePilot()
        let session = PilotSession(
            config: nil, adapter: adapter, enabled: false,
            onVerified: { _, _, _, _, _ in XCTFail("Unexpected admission"); return true },
            onEnd: { XCTFail("Unexpected session") })
        session.signIn(from: NSViewController())
        session.signOut()
        XCTAssertEqual(session.phase, .local)
        XCTAssertEqual(adapter.requests, 0)
        XCTAssertEqual(adapter.removals, 0)
    }

    func testProfileRemovalDuringSignInIgnoresLateSuccess() {
        let adapter = FakePilot()
        let session = PilotSession(
            config: config, adapter: adapter,
            onVerified: { _, _, _, _, _ in XCTFail("Unexpected admission"); return true },
            onEnd: {}, now: { self.start })
        session.signIn(from: NSViewController())
        session.recheck(config: nil, at: start)
        XCTAssertTrue(adapter.cancelled)
        adapter.canClear = false
        adapter.finish(.success(claims))
        XCTAssertEqual(session.phase, .cleanupFailed)
        adapter.canClear = true
        session.signOut()
        XCTAssertEqual(session.phase, .unavailable)
    }

    func testBridgeRefusalAndRetryThenExpiry() {
        var accepted = false
        var ends = 0
        var attempts = 0
        let adapter = FakePilot()
        let session = PilotSession(
            config: config, adapter: adapter,
            onVerified: { tenant, client, issuer, subject, expiry in
                attempts += 1
                XCTAssertEqual(tenant, self.tenant)
                XCTAssertEqual(client, self.client)
                XCTAssertEqual(issuer, self.claims["iss"] as? String)
                XCTAssertEqual(subject, "Case-Sensitive_1")
                XCTAssertEqual(expiry, 1_800_000_900_000)
                return accepted
            }, onEnd: { ends += 1 }, now: { self.start })
        session.signIn(from: NSViewController())
        adapter.finish(.success(claims))
        XCTAssertEqual(session.phase, .denied)
        XCTAssertEqual(ends, 1)
        XCTAssertEqual(adapter.removals, 1)
        accepted = true
        session.signIn(from: NSViewController())
        session.signIn(from: NSViewController())
        adapter.finish(.success(claims))
        XCTAssertEqual(session.phase, .signedIn(start.addingTimeInterval(900)))
        XCTAssertEqual(attempts, 2)
        session.recheck(config: config, at: start.addingTimeInterval(900))
        XCTAssertEqual(session.phase, .expired)
        XCTAssertEqual(ends, 2)
        XCTAssertEqual(adapter.removals, 2)
    }

    func testCancellationDiscardsLateResultAndCacheFailureKeepsAccessClosed() {
        let adapter = FakePilot()
        var ends = 0
        let session = PilotSession(
            config: config, adapter: adapter,
            onVerified: { _, _, _, _, _ in XCTFail("Unexpected admission"); return true },
            onEnd: { ends += 1 }, now: { self.start })
        session.signIn(from: NSViewController())
        session.signOut()
        XCTAssertTrue(adapter.cancelled)
        adapter.finish(.success(claims))
        XCTAssertEqual(session.phase, .signedOut)
        XCTAssertEqual(adapter.removals, 1)
        adapter.canClear = false
        session.signIn(from: NSViewController())
        adapter.finish(.success([:]))
        XCTAssertEqual(session.phase, .cleanupFailed)
        XCTAssertGreaterThan(ends, 0)
        adapter.canClear = true
        session.signOut()
        XCTAssertEqual(session.phase, .signedOut)
    }

    func testOldCompletionCannotReplaceANewAttempt() {
        let adapter = FakePilot()
        var admissions = 0
        let session = PilotSession(
            config: config, adapter: adapter,
            onVerified: { _, _, _, _, _ in admissions += 1; return true },
            onEnd: {}, now: { self.start })
        session.signIn(from: NSViewController())
        let previous = adapter.finish
        previous(.cancelled)
        XCTAssertEqual(session.phase, .signedOut)
        session.signIn(from: NSViewController())
        previous(.success(claims))
        XCTAssertEqual(session.phase, .signingIn)
        XCTAssertEqual(admissions, 0)
        adapter.finish(.failed)
        XCTAssertEqual(session.phase, .failed)
        XCTAssertEqual(admissions, 0)
    }

    func testSignOutAndProfileRemovalRetireTheSameSession() {
        let adapter = FakePilot()
        var ends = 0
        let session = PilotSession(
            config: config, adapter: adapter, onVerified: { _, _, _, _, _ in true },
            onEnd: { ends += 1 }, now: { self.start })
        session.signIn(from: NSViewController())
        adapter.finish(.success(claims))
        session.signOut()
        XCTAssertEqual(session.phase, .signedOut)
        session.signIn(from: NSViewController())
        adapter.finish(.success(claims))
        session.recheck(config: nil, at: start)
        XCTAssertEqual(session.phase, .unavailable)
        XCTAssertEqual(ends, 2)
        XCTAssertEqual(adapter.removals, 2)
    }
}

@MainActor
private final class FakePilot: PilotAdapter {
    var cancelled = false
    var canClear = true
    var requests = 0
    var removals = 0
    var finish: (PilotResult) -> Void = { _ in XCTFail("No request") }

    func acquire(from presenter: NSViewController, _ completion: @escaping (PilotResult) -> Void) {
        requests += 1
        finish = completion
    }
    func cancel() { cancelled = true }
    func clear() -> Bool {
        removals += 1
        return canClear
    }
}
