import XCTest
@testable import LinkFlow

final class RuleListReordererTests: XCTestCase {
    func testReorderedRulesMovesVisibleRulesAndRenumbersPriorities() {
        let first = RoutingRule(
            name: "First",
            matchMode: .prefix,
            pattern: "https://a.example.com",
            targetBrowserId: "com.apple.Safari",
            priority: 1
        )
        let second = RoutingRule(
            name: "Second",
            matchMode: .prefix,
            pattern: "https://b.example.com",
            targetBrowserId: "com.google.Chrome",
            priority: 2
        )
        let third = RoutingRule(
            name: "Third",
            matchMode: .prefix,
            pattern: "https://c.example.com",
            targetBrowserId: "com.microsoft.edgemac",
            priority: 3
        )

        let reordered = RuleListReorderer.reorderedRules(
            allRules: [first, second, third],
            displayedRules: [first, second, third],
            fromOffsets: IndexSet(integer: 2),
            toOffset: 0
        )

        XCTAssertEqual(reordered.map(\.name), ["Third", "First", "Second"])
        XCTAssertEqual(reordered.map(\.priority), [1, 2, 3])
    }

    func testReorderedRulesOnlyReordersFilteredSubset() {
        let alpha = RoutingRule(
            name: "Alpha",
            matchMode: .prefix,
            pattern: "https://alpha.example.com",
            targetBrowserId: "com.apple.Safari",
            priority: 1
        )
        let beta = RoutingRule(
            name: "Beta",
            matchMode: .prefix,
            pattern: "https://beta.example.com",
            targetBrowserId: "com.google.Chrome",
            priority: 2
        )
        let gamma = RoutingRule(
            name: "Gamma",
            matchMode: .prefix,
            pattern: "https://gamma.example.com",
            targetBrowserId: "com.microsoft.edgemac",
            priority: 3
        )
        let delta = RoutingRule(
            name: "Delta",
            matchMode: .prefix,
            pattern: "https://delta.example.com",
            targetBrowserId: "company.thebrowser.Browser",
            priority: 4
        )

        let reordered = RuleListReorderer.reorderedRules(
            allRules: [alpha, beta, gamma, delta],
            displayedRules: [beta, delta],
            fromOffsets: IndexSet(integer: 1),
            toOffset: 0
        )

        XCTAssertEqual(reordered.map(\.name), ["Alpha", "Delta", "Gamma", "Beta"])
        XCTAssertEqual(reordered.map(\.priority), [1, 2, 3, 4])
    }
}
