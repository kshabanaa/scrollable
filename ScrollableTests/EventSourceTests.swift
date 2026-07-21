import XCTest
@testable import Scrollable

final class EventSourceTests: XCTestCase {
    @MainActor
    func testAppKitDiagnosticSourceLifecycle() {
        let source = NSEventSource()
        XCTAssertEqual(source.kind, .appKit)
        XCTAssertTrue(source.start())
        XCTAssertTrue(source.isRunning)
        source.stop()
        XCTAssertFalse(source.isRunning)
    }

    func testCoreGraphicsSourceDeclaresReleaseKind() {
        let source = CGEventTapSource()
        XCTAssertEqual(source.kind, .coreGraphics)
        XCTAssertFalse(source.isRunning)
    }
}
