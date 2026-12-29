import XCTest

final class ApplicationTests: XCTestCase {
    func testXcodeApplicationBundle() {
        let app = Bundle.main
        XCTAssertEqual(app.bundleIdentifier, "ai.idle.mac")
        XCTAssertNotNil(app.executableURL)
        for resource in ["Idle.icns", "LICENSE", "ThirdPartyNotices.txt"] {
            XCTAssertNotNil(app.url(forResource: resource, withExtension: nil), resource)
        }
        for helper in ["idle-mac-host", "spec"] {
            XCTAssertFalse(
                FileManager.default.fileExists(
                    atPath: app.bundleURL.appendingPathComponent("Contents/Helpers/\(helper)").path))
        }
    }
}
