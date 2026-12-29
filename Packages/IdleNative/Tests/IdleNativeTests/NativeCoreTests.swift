import IdleNative
import XCTest

final class NativeCoreTests: XCTestCase {
    func testCoreAcceptsAndDecodesAWorkspaceRequest() throws {
        let core = try NativeCore()
        _ = try core.send(.start)
        let effects = try core.send(.workspace(.load))
        XCTAssertTrue(
            effects.requests.contains { request in
                if case .workspace(.list) = request.effect { return true }
                return false
            })
        XCTAssertNil(try core.read().sessions.selected)
    }

    func testMissingSpecReportsANativeError() {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        XCTAssertThrowsError(try NativeCore.validate(missing)) { error in
            XCTAssertTrue(error is NativeError)
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
    }
}
