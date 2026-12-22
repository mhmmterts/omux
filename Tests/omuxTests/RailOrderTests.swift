import XCTest
@testable import omux

/// The rail lists the projects with work in them, then folds the quiet ones behind one tile.
/// The workspace rail lost that fold when it replaced the old project rail.
final class RailOrderTests: XCTestCase {
    private func group(_ name: String) -> TabGroup { TabGroup(name: name) }

    private func split(_ groups: [TabGroup], active: Set<String>,
                       seen: [String: Double] = [:]) -> (active: [TabGroup], idle: [TabGroup]) {
        RailOrder.split(groups, isActive: { active.contains($0.name) },
                        lastActivity: { Date(timeIntervalSince1970: seen[$0.name] ?? 0) })
    }

    func testTheQuietProjectsComeAfterTheBusyOnes() {
        let groups = [group("api"), group("studio"), group("docs")]
        let parts = split(groups, active: ["studio"])
        XCTAssertEqual(parts.active.map(\.name), ["studio"])
        XCTAssertEqual(Set(parts.idle.map(\.name)), ["api", "docs"])
    }

    func testTheQuietProjectsAreMostRecentlyUsedFirst() {
        let groups = [group("api"), group("docs"), group("old")]
        let parts = split(groups, active: [], seen: ["api": 10, "docs": 30, "old": 1])
        XCTAssertEqual(parts.idle.map(\.name), ["docs", "api", "old"])
    }

    func testTwoOrMoreQuietProjectsFoldAway() {
        let idle = [group("api"), group("docs")]
        XCTAssertFalse(RailOrder.listed(idle: idle, shownID: nil, expanded: false))
    }

    func testOneQuietProjectIsNotWorthAStack() {
        XCTAssertTrue(RailOrder.listed(idle: [group("api")], shownID: nil, expanded: false))
    }

    func testTheStackOpensWhenAsked() {
        let idle = [group("api"), group("docs")]
        XCTAssertTrue(RailOrder.listed(idle: idle, shownID: nil, expanded: true))
    }

    func testAStackHoldingTheProjectOnShowListsItself() {
        let idle = [group("api"), group("docs")]
        XCTAssertTrue(RailOrder.listed(idle: idle, shownID: idle[1].id, expanded: false))
    }
}
