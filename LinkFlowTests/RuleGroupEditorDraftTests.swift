import XCTest
@testable import LinkFlow

final class RuleGroupEditorDraftTests: XCTestCase {
    func testApplyingNewGroupAppendsGroupWithDefaultFolderIcon() {
        let configuration = AppConfiguration()
        let draft = RuleGroupEditorDraft(name: "开发", icon: "")

        let result = draft.applying(to: configuration)

        XCTAssertEqual(result.configuration.ruleGroups.count, 1)
        XCTAssertEqual(result.configuration.ruleGroups.first?.name, "开发")
        XCTAssertEqual(result.configuration.ruleGroups.first?.icon, "folder")
        XCTAssertEqual(result.groupID, result.configuration.ruleGroups.first?.id)
    }

    func testApplyingEditedGroupPreservesRuleMembership() {
        let rule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let group = RuleGroup(
            name: "旧名称",
            ruleIds: [rule.id],
            icon: "folder"
        )
        let configuration = AppConfiguration(
            rules: [rule],
            ruleGroups: [group]
        )
        let draft = RuleGroupEditorDraft(
            groupID: group.id,
            name: "新名称",
            icon: "hammer"
        )

        let result = draft.applying(to: configuration)

        XCTAssertEqual(result.configuration.ruleGroups.count, 1)
        XCTAssertEqual(result.configuration.ruleGroups.first?.name, "新名称")
        XCTAssertEqual(result.configuration.ruleGroups.first?.icon, "hammer")
        XCTAssertEqual(result.configuration.ruleGroups.first?.ruleIds, [rule.id])
    }

    func testDeletingGroupRemovesOnlyGroup() {
        let rule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let group = RuleGroup(
            name: "开发",
            ruleIds: [rule.id],
            icon: "hammer"
        )
        let configuration = AppConfiguration(
            rules: [rule],
            ruleGroups: [group]
        )
        let draft = RuleGroupEditorDraft(
            groupID: group.id,
            name: group.name,
            icon: group.icon
        )

        let result = draft.deleting(from: configuration)

        XCTAssertEqual(result?.deletedGroupID, group.id)
        XCTAssertTrue(result?.configuration.ruleGroups.isEmpty == true)
        XCTAssertEqual(result?.configuration.rules, [rule])
    }
}
