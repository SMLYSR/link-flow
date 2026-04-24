import XCTest
@testable import LinkFlow

final class ModelCodableTests: XCTestCase {
    func testRoutingRuleInitializesAndRoundTripsThroughCodable() throws {
        let rule = RoutingRule(
            id: UUID(uuidString: "11111111-1111-1111-1111-111111111111")!,
            name: "GitHub",
            isEnabled: true,
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Profile 1",
            priority: 1
        )

        let decoded = try roundTrip(rule, as: RoutingRule.self)

        XCTAssertEqual(decoded, rule)
        XCTAssertEqual(decoded.id, rule.id)
        XCTAssertEqual(decoded.matchMode, .prefix)
    }

    func testDetectedBrowserInitializesAndRoundTripsThroughCodable() throws {
        let profile = BrowserProfile(id: "Default", displayName: "Personal", isDefault: true)
        let browser = DetectedBrowser(
            id: "com.google.Chrome",
            name: "Google Chrome",
            path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
            icon: Data([0x01, 0x02]),
            profiles: [profile]
        )

        let decoded = try roundTrip(browser, as: DetectedBrowser.self)

        XCTAssertEqual(decoded, browser)
        XCTAssertEqual(decoded.profiles.first?.displayName, "Personal")
    }

    func testAppConfigurationInitializesAndRoundTripsThroughCodable() throws {
        let ruleId = UUID(uuidString: "22222222-2222-2222-2222-222222222222")!
        let rule = RoutingRule(
            id: ruleId,
            name: "Jira",
            matchMode: .regex,
            pattern: ".*jira.*",
            targetBrowserId: "com.microsoft.edgemac",
            priority: 0
        )
        let group = RuleGroup(
            id: UUID(uuidString: "33333333-3333-3333-3333-333333333333")!,
            name: "Work",
            ruleIds: [ruleId],
            icon: "briefcase"
        )
        let recent = RecentURL(
            id: UUID(uuidString: "44444444-4444-4444-4444-444444444444")!,
            url: "https://jira.example.com/PR-123",
            matchedRuleName: "Jira",
            targetBrowserName: "Microsoft Edge",
            timestamp: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let configuration = AppConfiguration(
            rules: [rule],
            fallback: FallbackConfig(fallbackBrowserId: "com.apple.Safari"),
            ruleGroups: [group],
            isInterceptionEnabled: false,
            recentURLLimit: 80,
            recentURLs: [recent]
        )

        let decoded = try roundTrip(configuration, as: AppConfiguration.self)

        XCTAssertEqual(decoded, configuration)
        XCTAssertEqual(decoded.rules.first?.matchMode, .regex)
        XCTAssertFalse(decoded.isInterceptionEnabled)
        XCTAssertEqual(decoded.recentURLLimit, 80)
    }

    func testDefaultConfigurationUsesSafariFallbackAndInterceptionEnabled() {
        let configuration = AppConfiguration()

        XCTAssertEqual(configuration.fallback.fallbackBrowserId, FallbackConfig.safariBrowserId)
        XCTAssertTrue(configuration.isInterceptionEnabled)
        XCTAssertEqual(configuration.recentURLLimit, AppConfiguration.defaultRecentURLLimit)
        XCTAssertTrue(configuration.rules.isEmpty)
        XCTAssertTrue(configuration.recentURLs.isEmpty)
    }

    func testAppConfigurationDecodingFallsBackToDefaultRecentLimit() throws {
        let json = """
        {
          "fallback" : {
            "fallbackBrowserId" : "com.apple.Safari"
          },
          "isInterceptionEnabled" : true,
          "recentURLs" : [],
          "ruleGroups" : [],
          "rules" : []
        }
        """

        let decoder = JSONDecoder()
        let configuration = try decoder.decode(
            AppConfiguration.self,
            from: Data(json.utf8)
        )

        XCTAssertEqual(configuration.recentURLLimit, AppConfiguration.defaultRecentURLLimit)
    }

    private func roundTrip<T: Codable>(_ value: T, as type: T.Type) throws -> T {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let data = try encoder.encode(value)
        return try decoder.decode(type, from: data)
    }
}
