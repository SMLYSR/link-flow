import XCTest
@testable import LinkFlow

final class RuleCardViewModelTests: XCTestCase {
    func testViewModelFormatsKnownBrowserAndProfile() {
        let rule = RoutingRule(
            name: "GitHub",
            isEnabled: true,
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "工作",
            priority: 3
        )

        let viewModel = RuleCardViewModel(rule: rule)

        XCTAssertEqual(viewModel.title, "GitHub")
        XCTAssertEqual(viewModel.matchModeLabel, "前缀")
        XCTAssertEqual(viewModel.patternText, "https://github.com")
        XCTAssertEqual(viewModel.targetText, "Chrome (工作)")
        XCTAssertEqual(viewModel.statusText, "已启用")
        XCTAssertEqual(viewModel.statusSymbolName, "bolt.fill")
        XCTAssertEqual(viewModel.priorityText, "#3")
    }

    func testViewModelFormatsRegexAndUnknownBrowserFallback() {
        let rule = RoutingRule(
            name: "Internal Tools",
            isEnabled: false,
            matchMode: .regex,
            pattern: ".*tools.*",
            targetBrowserId: "com.example.Team-Browser",
            priority: 8
        )

        let viewModel = RuleCardViewModel(rule: rule)

        XCTAssertEqual(viewModel.matchModeLabel, "正则")
        XCTAssertEqual(viewModel.browserName, "Team Browser")
        XCTAssertEqual(viewModel.targetText, "Team Browser")
        XCTAssertEqual(viewModel.statusText, "已停用")
        XCTAssertEqual(viewModel.statusSymbolName, "pause.circle.fill")
    }
}
