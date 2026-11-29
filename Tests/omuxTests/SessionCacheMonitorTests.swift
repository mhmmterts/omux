import XCTest
@testable import omux

/// What a sidebar redraw costs. The monitor is asked for a label on every draw, and finding the
/// transcript means walking the process table to see which conversation the session is on.
@MainActor
final class SessionCacheMonitorTests: XCTestCase {

    /// Finding the transcript walks the process table, and the sidebar asks for the label on
    /// every redraw. The closure is called only when a reading is due, not once per draw.
    func testTheTranscriptIsLookedForOnlyWhenAReadingIsDue() {
        var calls = 0
        let monitor = SessionCacheMonitor()
        let id = UUID()
        for _ in 0..<50 {
            _ = monitor.label(for: id, transcript: { calls += 1; return nil }())
            _ = monitor.note(for: id, transcript: { calls += 1; return nil }())
        }
        XCTAssertEqual(calls, 1, "50 redraws cost one look, not 100")
    }

    /// With the interval behind us, the next draw looks again: the conversation under a session
    /// changes, and the note has to follow it.
    func testTheNextLookHappensOnceTheIntervalHasPassed() {
        var calls = 0
        let monitor = SessionCacheMonitor(interval: 0)
        let id = UUID()
        _ = monitor.label(for: id, transcript: { calls += 1; return nil }())
        _ = monitor.label(for: id, transcript: { calls += 1; return nil }())
        XCTAssertEqual(calls, 2)
    }
}
