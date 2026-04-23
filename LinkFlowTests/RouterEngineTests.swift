import XCTest
@testable import LinkFlow

final class RouterEngineTests: XCTestCase {
    func testRE01_prefixMatchHitsRule() {
        let rule = makeRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Profile 1"
        )
        let result = makeEngine(rules: [rule]).route("https://github.com/user/repo")

        XCTAssertFalse(result.isFallback)
        XCTAssertEqual(result.matchedRule?.id, rule.id)
        XCTAssertEqual(result.targetBrowserId, "com.google.Chrome")
        XCTAssertEqual(result.targetProfileId, "Profile 1")
    }

    func testRE02_prefixMissUsesFallback() {
        let rule = makeRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com"
        )
        let result = makeEngine(rules: [rule]).route("https://gitlab.com/repo")

        XCTAssertTrue(result.isFallback)
        XCTAssertNil(result.matchedRule)
        XCTAssertEqual(result.targetBrowserId, FallbackConfig.safariBrowserId)
    }

    func testRE03_regexMatchHitsRule() {
        let rule = makeRule(
            name: "Jira PR",
            matchMode: .regex,
            pattern: #".*jira.*PR-\d+"#,
            targetBrowserId: "com.microsoft.edgemac"
        )
        let result = makeEngine(rules: [rule]).route("https://jira.company.com/PR-123")

        XCTAssertFalse(result.isFallback)
        XCTAssertEqual(result.matchedRule?.id, rule.id)
        XCTAssertEqual(result.targetBrowserId, "com.microsoft.edgemac")
    }

    func testRE04_regexMissUsesFallback() {
        let rule = makeRule(
            name: "Jira",
            matchMode: .regex,
            pattern: ".*jira.*"
        )
        let result = makeEngine(rules: [rule]).route("https://google.com")

        XCTAssertTrue(result.isFallback)
        XCTAssertNil(result.matchedRule)
    }

    func testRE05_lowerPriorityNumberWins() {
        let lowerPriority = makeRule(
            name: "Rule A",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.apple.Safari",
            priority: 2
        )
        let higherPriority = makeRule(
            name: "Rule B",
            matchMode: .prefix,
            pattern: "https://github.com/user",
            targetBrowserId: "com.google.Chrome",
            priority: 1
        )
        let result = makeEngine(rules: [lowerPriority, higherPriority])
            .route("https://github.com/user/repo")

        XCTAssertFalse(result.isFallback)
        XCTAssertEqual(result.matchedRule?.id, higherPriority.id)
        XCTAssertEqual(result.targetBrowserId, "com.google.Chrome")
    }

    func testRE06_disabledRuleIsSkipped() {
        let disabledRule = makeRule(
            name: "Disabled",
            isEnabled: false,
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            priority: 0
        )
        let enabledRule = makeRule(
            name: "Enabled",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.apple.Safari",
            priority: 1
        )
        let result = makeEngine(rules: [disabledRule, enabledRule])
            .route("https://github.com/user/repo")

        XCTAssertFalse(result.isFallback)
        XCTAssertEqual(result.matchedRule?.id, enabledRule.id)
        XCTAssertEqual(result.targetBrowserId, "com.apple.Safari")
    }

    func testRE07_emptyRuleListUsesFallback() {
        let fallback = FallbackConfig(
            fallbackBrowserId: "com.google.Chrome",
            fallbackProfileId: "Default"
        )
        let result = makeEngine(rules: [], fallback: fallback)
            .route("https://example.com")

        XCTAssertTrue(result.isFallback)
        XCTAssertNil(result.matchedRule)
        XCTAssertEqual(result.targetBrowserId, "com.google.Chrome")
        XCTAssertEqual(result.targetProfileId, "Default")
    }

    func testRE08_invalidRegexIsSkipped() {
        let invalidRegex = makeRule(
            name: "Broken",
            matchMode: .regex,
            pattern: "[invalid"
        )
        let result = makeEngine(rules: [invalidRegex])
            .route("https://jira.company.com/PR-123")

        XCTAssertTrue(result.isFallback)
        XCTAssertNil(result.matchedRule)
    }

    func testGlobalInterceptionDisabledUsesFallback() {
        let rule = makeRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome"
        )
        let configuration = AppConfiguration(
            rules: [rule],
            isInterceptionEnabled: false
        )
        let result = RouterEngine(configuration: configuration)
            .route("https://github.com/user/repo")

        XCTAssertTrue(result.isFallback)
        XCTAssertNil(result.matchedRule)
        XCTAssertEqual(result.targetBrowserId, FallbackConfig.safariBrowserId)
    }

    private func makeEngine(
        rules: [RoutingRule],
        fallback: FallbackConfig = FallbackConfig()
    ) -> RouterEngine {
        RouterEngine(
            configuration: AppConfiguration(rules: rules, fallback: fallback)
        )
    }

    private func makeRule(
        name: String,
        isEnabled: Bool = true,
        matchMode: RoutingRule.MatchMode,
        pattern: String,
        targetBrowserId: String = "com.google.Chrome",
        targetProfileId: String? = nil,
        priority: Int = 0
    ) -> RoutingRule {
        RoutingRule(
            name: name,
            isEnabled: isEnabled,
            matchMode: matchMode,
            pattern: pattern,
            targetBrowserId: targetBrowserId,
            targetProfileId: targetProfileId,
            priority: priority
        )
    }
}
