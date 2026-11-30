import XCTest
@testable import omux

/// The pane's geometry, and the gutter's.
///
/// `Container.finite` and the narrow-pane clamp exist because `place()` divides the pane's
/// bounds and hands the slices straight to the session and the scrollbar: a width below the
/// scrollbar's strip used to leave the session a negative one. The infinite and NaN cases are
/// checked on the function, not through `NSView.frame`: AppKit traps in
/// `_NSViewValidateGeometry` on a NaN frame and hangs on an infinite one, long before `place()`
/// is reached, so a view is the wrong place to test them from.
@MainActor
final class PaneGeometryTests: XCTestCase {
    private func pane(_ bounds: NSRect) -> (TerminalHost.Container, TermView, TerminalScrollbar) {
        let container = TerminalHost.Container(frame: bounds)
        let term = TermView(tabID: UUID())
        let bar = TerminalScrollbar(term: term)
        container.addSubview(term)
        container.addSubview(bar)
        container.place()
        return (container, term, bar)
    }

    func testAnInfiniteRectIsMadeFinite() {
        let room = TerminalHost.Container.finite(NSRect(x: 0, y: 0, width: CGFloat.infinity, height: CGFloat.infinity))
        XCTAssertEqual(room.width, 0)
        XCTAssertEqual(room.height, 0)
    }

    func testANaNRectIsMadeFinite() {
        let room = TerminalHost.Container.finite(NSRect(x: CGFloat.nan, y: CGFloat.nan, width: CGFloat.nan, height: CGFloat.nan))
        XCTAssertTrue(room.origin.x.isFinite && room.origin.y.isFinite)
        XCTAssertEqual(room.width, 0)
        XCTAssertEqual(room.height, 0)
    }

    func testAnOrdinaryRectIsLeftAlone() {
        let rect = NSRect(x: 2, y: 3, width: 800, height: 500)
        XCTAssertEqual(TerminalHost.Container.finite(rect), rect)
    }

    func testAPaneNarrowerThanTheScrollbarLeavesNoNegativeWidth() {
        let (_, term, bar) = pane(NSRect(x: 0, y: 0, width: 3, height: 500))
        XCTAssertGreaterThanOrEqual(term.frame.width, 0, "a negative width reaches the terminal as columns")
        XCTAssertGreaterThanOrEqual(bar.frame.width, 0)
    }

    func testAnOrdinaryPaneSplitsAsBefore() {
        let (_, term, bar) = pane(NSRect(x: 0, y: 0, width: 800, height: 500))
        XCTAssertEqual(term.frame.width, 800 - TerminalScrollbar.width)
        XCTAssertEqual(term.frame.height, 500)
        XCTAssertEqual(bar.frame.width, TerminalScrollbar.width)
    }

    /// The gutter's own arithmetic: a drag never leaves the panel outside its limits, and a
    /// width that is not a finite number takes the default instead of reaching the layout.
    func testTheGutterKeepsThePanelWithinItsLimits() {
        XCTAssertEqual(PanelHandle.clamp(250), 250)
        XCTAssertEqual(PanelHandle.clamp(10), 220)
        XCTAssertEqual(PanelHandle.clamp(4000), 900)
        XCTAssertEqual(PanelHandle.clamp(Double.nan), 250)
        XCTAssertEqual(PanelHandle.clamp(Double.infinity), 250)
        XCTAssertEqual(PanelHandle.clamp(-Double.infinity), 250)
    }
}
