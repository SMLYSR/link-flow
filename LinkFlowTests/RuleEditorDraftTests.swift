import XCTest
@testable import LinkFlow

final class RuleEditorDraftTests: XCTestCase {
    func testMakeDraftForNewRulePrefersSelectedGroupAndFirstBrowser() {
        let workGroup = RuleGroup(name: "工作", icon: "briefcase")
        let configuration = AppConfiguration(ruleGroups: [workGroup])
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(id: "Profile 1", displayName: "工作")
                ]
            )
        ]

        let draft = RuleEditorDraft.makeDraft(
            configuration: configuration,
            preferredGroupID: workGroup.id,
            availableBrowsers: browsers
        )

        XCTAssertNil(draft.ruleID)
        XCTAssertEqual(draft.groupID, workGroup.id)
        XCTAssertEqual(draft.targetBrowserId, "com.google.Chrome")
        XCTAssertNil(draft.targetProfileId)
    }

    func testApplyingNewRuleAppendsRuleAndAddsGroupMembership() {
        let group = RuleGroup(name: "开发", icon: "hammer")
        let configuration = AppConfiguration(ruleGroups: [group])
        let draft = RuleEditorDraft(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Profile 1",
            groupID: group.id
        )

        let result = draft.applying(to: configuration)

        XCTAssertEqual(result.configuration.rules.count, 1)
        XCTAssertEqual(result.configuration.rules.first?.name, "GitHub")
        XCTAssertEqual(result.configuration.rules.first?.priority, 1)
        XCTAssertEqual(result.configuration.ruleGroups.first?.ruleIds, [result.ruleID])
    }

    func testApplyingEditedRuleMovesMembershipBetweenGroups() {
        let rule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 2
        )
        let sourceGroup = RuleGroup(name: "开发", ruleIds: [rule.id], icon: "hammer")
        let targetGroup = RuleGroup(name: "个人", icon: "person")
        let configuration = AppConfiguration(
            rules: [rule],
            ruleGroups: [sourceGroup, targetGroup]
        )
        let draft = RuleEditorDraft(
            ruleID: rule.id,
            name: "GitHub PR",
            matchMode: .regex,
            pattern: "https://github\\.com/.*/pull/.*",
            targetBrowserId: "com.apple.Safari",
            groupID: targetGroup.id
        )

        let result = draft.applying(to: configuration)

        XCTAssertEqual(result.ruleID, rule.id)
        XCTAssertEqual(result.configuration.rules.first?.name, "GitHub PR")
        XCTAssertEqual(result.configuration.rules.first?.matchMode, .regex)
        XCTAssertEqual(result.configuration.rules.first?.priority, 2)
        XCTAssertTrue(result.configuration.ruleGroups[0].ruleIds.isEmpty)
        XCTAssertEqual(result.configuration.ruleGroups[1].ruleIds, [rule.id])
    }

    func testReconcileSelectionClearsUnknownProfile() {
        var draft = RuleEditorDraft(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Profile 9"
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(id: "Default", displayName: "默认")
                ]
            )
        ]

        draft.reconcileSelection(availableBrowsers: browsers)

        XCTAssertNil(draft.targetProfileId)
    }
}
