import SwiftUI
import XCTest
@testable import LinkFlow

final class SettingsNavigationStateTests: XCTestCase {
    func testAllRulesSelectionShowsSortedRulesAndRuleTitles() {
        let firstRule = RoutingRule(
            name: "Later",
            matchMode: .prefix,
            pattern: "https://b.example.com",
            targetBrowserId: "com.apple.Safari",
            priority: 20
        )
        let secondRule = RoutingRule(
            name: "Earlier",
            matchMode: .prefix,
            pattern: "https://a.example.com",
            targetBrowserId: "com.google.Chrome",
            priority: 10
        )
        let state = SettingsNavigationState(
            configuration: AppConfiguration(rules: [firstRule, secondRule]),
            selection: .allRules
        )

        XCTAssertEqual(state.navigationTitle, "全部规则")
        XCTAssertEqual(state.summarySubtitle, "按优先级排序")
        XCTAssertEqual(state.displayedRules.map(\.name), ["Earlier", "Later"])
        XCTAssertEqual(state.detailTitle, "规则详情")
    }

    func testGroupSelectionFiltersRulesAndUsesGroupLabels() {
        let groupedRule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let otherRule = RoutingRule(
            name: "Docs",
            matchMode: .prefix,
            pattern: "https://developer.apple.com",
            targetBrowserId: "com.apple.Safari",
            priority: 2
        )
        let group = RuleGroup(
            name: "开发",
            ruleIds: [groupedRule.id],
            icon: "hammer"
        )
        let state = SettingsNavigationState(
            configuration: AppConfiguration(
                rules: [groupedRule, otherRule],
                ruleGroups: [group]
            ),
            selection: .group(group.id)
        )

        XCTAssertEqual(state.navigationTitle, "开发")
        XCTAssertEqual(state.summarySubtitle, "此分组中的规则")
        XCTAssertEqual(state.detailTitle, "开发")
        XCTAssertEqual(state.detailSubtitle, "分组导航已生效")
        XCTAssertEqual(state.emptyStateSymbolName, "hammer")
        XCTAssertEqual(state.displayedRules.map(\.name), ["GitHub"])
    }

    func testGeneralAndAboutSelectionsUseDedicatedPlaceholders() {
        let generalState = SettingsNavigationState(
            configuration: AppConfiguration(),
            selection: .general
        )
        let aboutState = SettingsNavigationState(
            configuration: AppConfiguration(),
            selection: .about
        )

        XCTAssertEqual(generalState.navigationTitle, "通用设置")
        XCTAssertEqual(generalState.summarySubtitle, "系统级行为与兜底策略")
        XCTAssertEqual(generalState.detailSubtitle, "默认浏览器、Fallback 与登录项")
        XCTAssertEqual(generalState.emptyStateTitle, "暂无可展示内容")
        XCTAssertEqual(generalState.emptyStateSymbolName, "slider.horizontal.3")
        XCTAssertEqual(generalState.displayedRules.count, 0)

        XCTAssertEqual(aboutState.navigationTitle, "关于")
        XCTAssertEqual(aboutState.detailTitle, "关于 LinkFlow")
        XCTAssertEqual(aboutState.summarySubtitle, "应用名、版本与产品简介")
        XCTAssertEqual(aboutState.detailSubtitle, "应用图标、版本与产品简介")
        XCTAssertEqual(aboutState.emptyStateTitle, "关于 LinkFlow")
        XCTAssertEqual(aboutState.emptyStateSymbolName, "info.circle")
    }

    func testSidebarItemsUpdateSelectionForSettingsAndGroups() throws {
        let group = RuleGroup(name: "开发内容", icon: "hammer")
        let sidebarView = SidebarView(
            groups: [group],
            selection: .constant(.allRules)
        )
        let generalItem = try XCTUnwrap(
            sidebarView.settingsItems.first(where: { $0.selection == .general })
        )
        let aboutItem = try XCTUnwrap(
            sidebarView.settingsItems.first(where: { $0.selection == .about })
        )
        let groupItem = try XCTUnwrap(
            sidebarView.ruleItems.first(where: { $0.selection == .group(group.id) })
        )
        var currentSelection: SettingsSidebarSelection? = .allRules

        generalItem.activate(selection: &currentSelection)
        XCTAssertEqual(currentSelection, .general)

        aboutItem.activate(selection: &currentSelection)
        XCTAssertEqual(currentSelection, .about)

        groupItem.activate(selection: &currentSelection)
        XCTAssertEqual(currentSelection, .group(group.id))
    }

    func testSettingsSelectionsUseTwoColumnLayoutWhileRuleSelectionsKeepThreeColumns() {
        XCTAssertEqual(
            SettingsWindow.usesSettingsDetailLayout(for: .general),
            true
        )
        XCTAssertEqual(
            SettingsWindow.usesSettingsDetailLayout(for: .about),
            true
        )
        XCTAssertEqual(
            SettingsWindow.usesSettingsDetailLayout(for: .allRules),
            false
        )
        XCTAssertEqual(
            SettingsWindow.usesSettingsDetailLayout(for: .group(UUID())),
            false
        )
    }

    func testRuleLayoutMetricsExpandForLongerRuleContentAndKeepWindowWiderThanColumns() {
        let shortRule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let longRule = RoutingRule(
            name: "Enterprise Dashboard For Very Long Internal Workspace Name",
            matchMode: .prefix,
            pattern: "https://intranet.example.com/teams/platform/observability/releases/very-long-path-segment",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Workspace Profile With A Long Name",
            priority: 1
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Google Chrome For Enterprise",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(
                        id: "Profile 1",
                        displayName: "Workspace Profile With A Long Name",
                        isDefault: false
                    )
                ]
            )
        ]
        let shortMetrics = SettingsWindow.layoutMetrics(
            configuration: AppConfiguration(rules: [shortRule]),
            selection: .allRules,
            availableBrowsers: browsers
        )
        let longMetrics = SettingsWindow.layoutMetrics(
            configuration: AppConfiguration(rules: [longRule]),
            selection: .allRules,
            availableBrowsers: browsers
        )

        XCTAssertGreaterThanOrEqual(
            longMetrics.rulesWindowMinWidth,
            longMetrics.sidebarMinWidth + longMetrics.summaryMinWidth + longMetrics.detailMinWidth
        )
        XCTAssertGreaterThan(longMetrics.summaryIdealWidth, shortMetrics.summaryIdealWidth)
        XCTAssertGreaterThanOrEqual(longMetrics.detailIdealWidth, shortMetrics.detailIdealWidth)
        XCTAssertGreaterThan(longMetrics.rulesWindowIdealWidth, shortMetrics.rulesWindowIdealWidth)
    }

    func testResponsiveRuleLayoutMetricsAllowCollapsedSidebarAndSmallerWindowWidth() {
        let rule = RoutingRule(
            name: "Responsive",
            matchMode: .prefix,
            pattern: "https://example.com/very/long/path",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Google Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app")
            )
        ]
        let expandedMetrics = SettingsWindow.layoutMetrics(
            configuration: AppConfiguration(rules: [rule]),
            selection: .allRules,
            availableBrowsers: browsers,
            availableWidth: 980,
            isSidebarCollapsed: false
        )
        let collapsedMetrics = SettingsWindow.layoutMetrics(
            configuration: AppConfiguration(rules: [rule]),
            selection: .allRules,
            availableBrowsers: browsers,
            availableWidth: 980,
            isSidebarCollapsed: true
        )
        let minimumWindowWidth = SettingsWindow.minimumResizableWindowWidth(
            configuration: AppConfiguration(rules: [rule]),
            selection: .allRules,
            availableBrowsers: browsers
        )

        XCTAssertEqual(expandedMetrics.widthClass, .compact)
        XCTAssertEqual(collapsedMetrics.sidebarMinWidth, 0)
        XCTAssertLessThan(collapsedMetrics.rulesWindowMinWidth, expandedMetrics.rulesWindowMinWidth)
        XCTAssertLessThan(minimumWindowWidth, expandedMetrics.rulesWindowMinWidth)
        XCTAssertLessThanOrEqual(minimumWindowWidth, 760)
    }

    func testRuleReorderingSupportRequiresRuleSelectionAndMultipleRules() {
        XCTAssertTrue(
            SettingsWindow.supportsRuleReordering(
                for: .allRules,
                displayedRuleCount: 2
            )
        )
        XCTAssertTrue(
            SettingsWindow.supportsRuleReordering(
                for: .group(UUID()),
                displayedRuleCount: 3
            )
        )
        XCTAssertFalse(
            SettingsWindow.supportsRuleReordering(
                for: .allRules,
                displayedRuleCount: 1
            )
        )
        XCTAssertFalse(
            SettingsWindow.supportsRuleReordering(
                for: .general,
                displayedRuleCount: 4
            )
        )
        XCTAssertFalse(
            SettingsWindow.supportsRuleReordering(
                for: .about,
                displayedRuleCount: 4
            )
        )
    }
}
