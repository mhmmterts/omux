import AppKit
import XCTest
@testable import omux

/// Hiding the terminal from inside `updateNSView` hung omux: AppKit rebuilds the window's
/// key-view loop when `isHidden` changes, which asks the hosting view for its responder node
/// and re-enters the SwiftUI update already running. Two hang reports on 2026-12-22, both
/// `TermView.swift:1116`, both from pressing "Open the composer for this session".
final class TerminalHiddenTests: XCTestCase {
    func testTheChangeIsNotMadeInsideTheUpdate() {
        let view = NSView()
        var pending: (() -> Void)?
        TerminalHost.hide(true, view) { pending = $0 }
        XCTAssertFalse(view.isHidden, "isHidden changed during the update that asked for it")
        pending?()
        XCTAssertTrue(view.isHidden)
    }

    func testNothingIsScheduledWhenTheViewAlreadyAgrees() {
        let view = NSView()
        var scheduled = 0
        TerminalHost.hide(false, view) { _ in scheduled += 1 }
        XCTAssertEqual(scheduled, 0)
    }

    func testShowingAgainIsDeferredToo() {
        let view = NSView()
        view.isHidden = true
        var pending: (() -> Void)?
        TerminalHost.hide(false, view) { pending = $0 }
        XCTAssertTrue(view.isHidden)
        pending?()
        XCTAssertFalse(view.isHidden)
    }

    func testAChangeNoLongerWantedIsDropped() {
        let view = NSView()
        var visible = false
        var pending: (() -> Void)?
        TerminalHost.hide(true, view, ifStill: { !visible }) { pending = $0 }
        visible = true
        pending?()
        XCTAssertFalse(view.isHidden, "shown again before the hide ran, and hidden anyway")
    }

    func testTheDefaultSchedulerLandsOnTheNextTurnOfTheMainLoop() {
        let view = NSView()
        TerminalHost.hide(true, view)
        XCTAssertFalse(view.isHidden)
        let done = expectation(description: "hidden")
        DispatchQueue.main.async { done.fulfill() }
        wait(for: [done], timeout: 2)
        XCTAssertTrue(view.isHidden)
    }
}
