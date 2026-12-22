import XCTest
@testable import omux

final class UsageRingsTests: XCTestCase {
    func testEveryRingHasAnEvenDiameter() {
        for index in 0..<3 {
            let diameter = UsageRings.diameter(index)
            XCTAssertEqual(diameter, diameter.rounded(), "ring \(index) is not on a whole point")
            XCTAssertEqual(diameter.truncatingRemainder(dividingBy: 2), 0, "ring \(index) diameter \(diameter) is odd")
        }
    }

    func testTheInnermostRingStaysWiderThanItsStroke() {
        XCTAssertGreaterThan(UsageRings.diameter(2), UsageRings.line * 2)
    }

    func testRingsNeverOverlap() {
        for index in 0..<2 {
            XCTAssertGreaterThanOrEqual(UsageRings.step, UsageRings.line, "rings \(index) and \(index + 1) overlap")
        }
    }
}
