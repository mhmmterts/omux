import XCTest
@testable import omux

final class UsageResetDateTests: XCTestCase {
    func testReadsResetTimesWithAndWithoutFractionalSeconds() throws {
        let expected = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-23T15:00:00Z"))
        for text in ["2026-12-23T15:00:00Z", "2026-12-23T15:00:00+00:00",
                     "2026-12-23T15:00:00.123Z", "2026-12-23T15:00:00.123456+00:00"] {
            let date = try XCTUnwrap(UsageMonitor.resetDate(text), text)
            XCTAssertEqual(date.timeIntervalSince(expected), 0, accuracy: 1, text)
        }
        XCTAssertNil(UsageMonitor.resetDate("soon"))
    }
}
