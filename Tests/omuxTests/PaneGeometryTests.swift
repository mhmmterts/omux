import XCTest
@testable import omux

/// The pane's geometry, and the gutter's. The infinite and NaN cases go through `finite`
/// rather than `NSView.frame`: AppKit traps on a NaN frame and hangs on an infinite one.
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

    func testTheGutterKeepsThePanelWithinItsLimits() {
        XCTAssertEqual(PanelHandle.clamp(250), 250)
        XCTAssertEqual(PanelHandle.clamp(10), 220)
        XCTAssertEqual(PanelHandle.clamp(4000), 900)
        XCTAssertEqual(PanelHandle.clamp(Double.nan), 250)
        XCTAssertEqual(PanelHandle.clamp(Double.infinity), 250)
        XCTAssertEqual(PanelHandle.clamp(-Double.infinity), 250)
    }
}
