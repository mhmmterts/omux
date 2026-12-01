import XCTest
@testable import omux

/// SwiftTerm's `calculateMouseHitLocked` converts a click to a grid cell with an unguarded
/// `Int()`, which traps on a value that is infinite or NaN; five crash reports between
/// 2026-11-29 and 2026-12-01 are that trap, all under `mouseUp`. Without the guard these
/// tests crash the test runner rather than failing.
@MainActor
final class MouseGuardTests: XCTestCase {
    private func term() -> TermView {
        let view = TermView(tabID: UUID())
        view.frame = NSRect(x: 0, y: 0, width: 800, height: 500)
        return view
    }

    private func click(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent {
        NSEvent.mouseEvent(with: type, location: point, modifierFlags: [], timestamp: 0,
                           windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1,
                           pressure: 1)!
    }

    func testAMouseUpAtANaNPointIsDropped() {
        let view = term()
        let event = click(.leftMouseUp, at: NSPoint(x: CGFloat.nan, y: CGFloat.nan))
        XCTAssertTrue(view.wouldTrapSwiftTermsMouseArithmetic(event))
        view.mouseUp(with: event)
    }

    func testAMouseUpAtAnInfinitePointIsDropped() {
        let view = term()
        let event = click(.leftMouseUp, at: NSPoint(x: CGFloat.infinity, y: 10))
        XCTAssertTrue(view.wouldTrapSwiftTermsMouseArithmetic(event))
        view.mouseUp(with: event)
    }

    func testTheOtherHandlersAreGuardedToo() {
        let view = term()
        let point = NSPoint(x: CGFloat.nan, y: 10)
        view.mouseDown(with: click(.leftMouseDown, at: point))
        view.mouseDragged(with: click(.leftMouseDragged, at: point))
        view.rightMouseDown(with: click(.rightMouseDown, at: point))
    }

    func testAnOrdinaryClickIsNotDropped() {
        let view = term()
        let event = click(.leftMouseUp, at: NSPoint(x: 40, y: 40))
        XCTAssertFalse(view.wouldTrapSwiftTermsMouseArithmetic(event),
                       "the guard must not swallow real clicks")
    }

    func testAClickOnAViewWithNoWindowIsNotDropped() {
        let view = term()
        XCTAssertNil(view.window)
        XCTAssertFalse(view.wouldTrapSwiftTermsMouseArithmetic(click(.leftMouseUp, at: NSPoint(x: 5, y: 5))))
    }
}
