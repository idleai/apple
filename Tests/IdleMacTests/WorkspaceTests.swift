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
}
