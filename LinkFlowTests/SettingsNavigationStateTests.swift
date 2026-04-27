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

    func testSettingsSelectionsPreferDoubleColumnWhileRuleSelectionsKeepThreeColumns() {
        XCTAssertEqual(
            SettingsWindow.preferredColumnVisibility(for: .general),
            .doubleColumn
        )
        XCTAssertEqual(
            SettingsWindow.preferredColumnVisibility(for: .about),
            .doubleColumn
        )
        XCTAssertEqual(
            SettingsWindow.preferredColumnVisibility(for: .allRules),
            .all
        )
        XCTAssertEqual(
            SettingsWindow.preferredColumnVisibility(for: .group(UUID())),
            .all
        )
    }
}
