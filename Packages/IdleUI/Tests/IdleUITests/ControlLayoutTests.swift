#if os(macOS)
    import IdleUI
    import SwiftUI
    import XCTest

    @MainActor
    final class ControlLayoutTests: XCTestCase {
        func testTogglingInspectorKeepsToolbarLayoutStable() {
            let closed = NSHostingView(rootView: IconButton("sidebar.right", "Inspector") {})
            let open = NSHostingView(rootView: IconButton("sidebar.right", "Inspector", on: true) {})
            XCTAssertGreaterThan(closed.fittingSize.width, 0)
            XCTAssertEqual(closed.fittingSize, open.fittingSize)
        }

        func testActivityCountDoesNotChangeRowHeight() {
            let empty = NSHostingView(rootView: NavRow("Activity", "clock") {})
            let selected = NSHostingView(rootView: NavRow("Activity", "clock", active: true, count: "100") {})
            XCTAssertGreaterThan(empty.fittingSize.height, 0)
            XCTAssertEqual(empty.fittingSize.height, selected.fittingSize.height)
        }
    }
#endif
