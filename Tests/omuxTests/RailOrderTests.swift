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

    /// Move to Idle on the project you are looking at left the stack open, so the choice read
    /// as doing nothing at all.
    func testSendingTheProjectOnShowToTheStackFoldsItAway() {
        var docs = group("docs")
        docs.forcedIdle = true
        let idle = [group("api"), docs]
        XCTAssertFalse(RailOrder.listed(idle: idle, shownID: docs.id, expanded: false))
    }

    func testTheRowsAreOneSequenceWithTheStackBetween() {
        let active = [group("studio")], idle = [group("api"), group("docs")]
        let folded = RailOrder.rows(active: active, idle: idle, listed: false)
        XCTAssertEqual(folded.map(\.id), ["\(active[0].id)", "idle-stack"])
        let open = RailOrder.rows(active: active, idle: idle, listed: true)
        XCTAssertEqual(open.map(\.id), ["\(active[0].id)", "idle-stack", "\(idle[0].id)", "\(idle[1].id)"])
    }

    func testTheRuleGoesAboveTheFirstUnpinnedProject() {
        var pinned = group("studio"); pinned.pinned = true
        let active = [pinned, group("api")]
        let rows = RailOrder.rows(active: active, idle: [], listed: false)
        XCTAssertEqual(rows.map(\.id), ["\(pinned.id)", "divider-\(active[1].id.uuidString)", "\(active[1].id)"])
    }

    func testNoStackForASingleQuietProject() {
        let rows = RailOrder.rows(active: [group("studio")], idle: [group("api")], listed: true)
        XCTAssertFalse(rows.contains { $0.id == "idle-stack" })
    }
}

/// "Move to Idle" was hidden on the workspace rail of 0.13, which listed every project and had
/// no stack to move one into. The stack is back, so the choice is offered again.
final class IdleChoiceTests: XCTestCase {
    func testAnOrdinaryProjectCanBeSentToTheStack() {
        XCTAssertEqual(GroupMenu.idleChoice(pinned: false, forcedIdle: false), .toIdle)
    }

    func testOneAlreadyInTheStackCanComeBack() {
        XCTAssertEqual(GroupMenu.idleChoice(pinned: false, forcedIdle: true), .toActive)
    }

    func testAPinnedProjectIsOfferedNeither() {
        XCTAssertEqual(GroupMenu.idleChoice(pinned: true, forcedIdle: false), .none)
        XCTAssertEqual(GroupMenu.idleChoice(pinned: true, forcedIdle: true), .none)
    }
}

/// The workspace rail of 0.13 waited 420 ms before sliding the names out, where the old project
/// rail opened in 120 ms. The wait is what made it feel slow.
final class RailHoverTests: XCTestCase {
    func testTheRailOpensAsFastAsTheOldOne() {
        XCTAssertEqual(WorkspaceRail.hoverOpenDelay, 120)
        XCTAssertEqual(Double(WorkspaceRail.hoverOpenDelay) / 1000, ProjectRail.hoverOpenDelay, accuracy: 0.001)
    }
}
