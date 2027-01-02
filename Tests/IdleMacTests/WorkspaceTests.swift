import IdleKit
import XCTest

@testable import IdleMac

@MainActor
final class WorkspaceTests: XCTestCase {
    func testBackRestoresFlowAndNavigator() {
        let window = Workspace()
        window.edit("spec/library.yaml", flow: "open-book")
        window.navigate(.activity)
        window.navigator = .activity
        window.showFind = true
        window.issuesOnly = true

        window.back()
        XCTAssertEqual(window.page, .editor)
        XCTAssertEqual(window.navigator, .spec)
        XCTAssertEqual(window.selectedDoc, "spec/library.yaml")
        XCTAssertEqual(window.flowID, "open-book")
        XCTAssertFalse(window.showFind)
        XCTAssertFalse(window.issuesOnly)

        window.back()
        XCTAssertEqual(window.page, .overview)
        XCTAssertFalse(window.canGoBack)
    }

    func testClosedWindowDropsDocumentAndErrorWhileOtherWindowStillLoads() async {
        let left = Workspace()
        let right = Workspace()
        let document = IdleKit.Document("readme", "original")
        XCTAssertFalse(right.accepts(left.request))
        await left.load({
            left.closeWindow()
            return [document]
        }) { left.preview = $0 }.value
        XCTAssertTrue(left.preview.isEmpty)

        await left.load({
            left.closeWindow()
            throw IdleError("Old window")
        }) { (_: String) in XCTFail("Unexpected success") }.value
        XCTAssertNil(left.notice)
        await right.load({ [document] }) { right.preview = $0 }.value
        XCTAssertEqual(right.preview, [document])
    }

    func testLateActivityAndProviderCannotFollowCheckoutSwitch() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: base) }
        let first = base.appendingPathComponent("first")
        let second = base.appendingPathComponent("second")
        for folder in [first, second] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let left = try Checkout.open(first, storage: base)
        let right = try Checkout.open(second, storage: base)
        let bridge = try Bridge(left)
        let window = Workspace()
        window.checkout = left
        let sheet = window.request
        await window.load({
            let activity = try await bridge.open(connected: false)
            window.checkout = right
            return activity
        }, exclusive: true) { model in
            window.model = model
            window.navigate(.activity)
        }.value
        XCTAssertEqual(window.checkout, right)
        XCTAssertNil(window.model)
        XCTAssertEqual(window.page, .overview)
        XCTAssertFalse(window.busy)

        var profile = Provider()
        profile.model = "first only"
        window.configure(profile, for: sheet)
        let destination = right.directory.appendingPathComponent("provider.json")
        XCTAssertNil(window.provider)
        XCTAssertFalse(FileManager.default.fileExists(atPath: destination.path))
        window.configure(profile, for: window.request)
        XCTAssertEqual(window.provider, profile)
        XCTAssertTrue(FileManager.default.fileExists(atPath: destination.path))
    }

    func testLoginChangeDropsPendingResultsInBothWindowsAndAllowsFreshLocalReads() async {
        var login = UUID()
        let left = Workspace(loginGeneration: { login })
        let right = Workspace(loginGeneration: { login })
        let old = left.request
        let other = right.request
        let document = IdleKit.Document("previous", "text")
        await left.load({
            await right.load({
                login = UUID()
                return Provider()
            }) { right.provider = $0 }.value
            return [document]
        }) { left.preview = $0 }.value
        XCTAssertFalse(left.accepts(old))
        XCTAssertFalse(right.accepts(other))
        XCTAssertTrue(left.preview.isEmpty)
        XCTAssertNil(right.provider)
        await left.load({ [document] }) { left.preview = $0 }.value
        XCTAssertEqual(left.preview, [document])
    }

    func testExternalBranchChangeRejectsFilePreviewAndPendingReply() async throws {
        let base = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: base) }
        let folder = base.appendingPathComponent("repo")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = try Checkout.git(folder, ["init", "-b", "main"])
        let file = folder.appendingPathComponent("readme")
        try "first".write(to: file, atomically: true, encoding: .utf8)
        let window = Workspace()
        window.checkout = try Checkout.open(folder, storage: base)
        window.openFile("readme")
        XCTAssertEqual(window.content, "first")
        await window.load({
            _ = try Checkout.git(folder, ["symbolic-ref", "HEAD", "refs/heads/other"])
            try "other".write(to: file, atomically: true, encoding: .utf8)
            return "late"
        }) { window.content = $0 }.value
        window.openFile("readme")
        XCTAssertEqual(window.content, "first")
        XCTAssertNotNil(window.notice)
        window.checkout = try Checkout.open(folder, storage: base)
        window.openFile("readme")
        XCTAssertEqual(window.content, "other")
    }
}
