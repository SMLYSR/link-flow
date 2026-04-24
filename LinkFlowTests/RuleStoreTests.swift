import Combine
import XCTest
@testable import LinkFlow

final class RuleStoreTests: XCTestCase {
    private var cancellables: Set<AnyCancellable> = []

    override func tearDown() {
        cancellables.removeAll()
        super.tearDown()
    }

    func testST01_saveAndLoadPreservesConfiguration() throws {
        let url = try temporaryRulesURL()
        let store = try RuleStore(configurationURL: url)
        let rule = RoutingRule(
            name: "GitHub",
            matchMode: .prefix,
            pattern: "https://github.com",
            targetBrowserId: "com.google.Chrome",
            targetProfileId: "Profile 1",
            priority: 0
        )
        let configuration = AppConfiguration(
            rules: [rule],
            fallback: FallbackConfig(fallbackBrowserId: "com.apple.Safari"),
            ruleGroups: [],
            isInterceptionEnabled: false,
            recentURLLimit: 50,
            recentURLs: []
        )

        try store.save(configuration)
        let reloaded = try RuleStore(configurationURL: url)

        XCTAssertEqual(reloaded.configuration, configuration)
    }

    func testST03_recentURLsKeepNewestFiftyEntries() throws {
        let url = try temporaryRulesURL()
        let store = try RuleStore(configurationURL: url)

        for index in 0..<55 {
            try store.addRecentURL(
                RecentURL(
                    url: "https://example.com/\(index)",
                    targetBrowserName: "Safari",
                    timestamp: Date(timeIntervalSince1970: TimeInterval(index))
                )
            )
        }

        XCTAssertEqual(store.configuration.recentURLs.count, 50)
        XCTAssertEqual(store.configuration.recentURLs.first?.url, "https://example.com/5")
        XCTAssertEqual(store.configuration.recentURLs.last?.url, "https://example.com/54")
    }

    func testRecentURLLimitCanBeLoweredAndTrimsExistingEntries() throws {
        let url = try temporaryRulesURL()
        let store = try RuleStore(configurationURL: url)

        for index in 0..<12 {
            try store.addRecentURL(
                RecentURL(
                    url: "https://example.com/\(index)",
                    targetBrowserName: "Safari",
                    timestamp: Date(timeIntervalSince1970: TimeInterval(index))
                )
            )
        }

        try store.update { configuration in
            configuration.recentURLLimit = 5
        }

        XCTAssertEqual(store.configuration.recentURLLimit, 5)
        XCTAssertEqual(store.configuration.recentURLs.count, 5)
        XCTAssertEqual(store.configuration.recentURLs.first?.url, "https://example.com/7")
        XCTAssertEqual(store.configuration.recentURLs.last?.url, "https://example.com/11")
    }

    func testST04_missingFileCreatesDefaultConfiguration() throws {
        let url = try temporaryRulesURL()

        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        let store = try RuleStore(configurationURL: url)

        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        XCTAssertEqual(store.configuration, AppConfiguration())
    }

    func testST04_emptyFileResetsToDefaultConfiguration() throws {
        let url = try temporaryRulesURL()
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        FileManager.default.createFile(atPath: url.path, contents: Data())

        let store = try RuleStore(configurationURL: url)

        XCTAssertEqual(store.configuration, AppConfiguration())
        XCTAssertGreaterThan(try Data(contentsOf: url).count, 0)
    }

    func testST05_changeNotificationPublishesSavedConfiguration() throws {
        let url = try temporaryRulesURL()
        let store = try RuleStore(configurationURL: url)
        let expectation = expectation(description: "configuration change published")
        let configuration = AppConfiguration(isInterceptionEnabled: false)

        store.configurationDidChange
            .sink { updated in
                XCTAssertEqual(updated, configuration)
                expectation.fulfill()
            }
            .store(in: &cancellables)

        try store.save(configuration)

        wait(for: [expectation], timeout: 1)
    }

    func testInvalidRegexRuleCannotBeSaved() throws {
        let url = try temporaryRulesURL()
        let store = try RuleStore(configurationURL: url)
        let invalidRule = RoutingRule(
            name: "Broken regex",
            matchMode: .regex,
            pattern: "[invalid",
            targetBrowserId: "com.google.Chrome",
            priority: 0
        )
        let configuration = AppConfiguration(rules: [invalidRule])

        do {
            try store.save(configuration)
            XCTFail("Saving an invalid regex rule should throw")
        } catch RuleStore.ValidationError.invalidRegex(let ruleId, let ruleName, let pattern) {
            XCTAssertEqual(ruleId, invalidRule.id)
            XCTAssertEqual(ruleName, invalidRule.name)
            XCTAssertEqual(pattern, invalidRule.pattern)
        }

        XCTAssertEqual(store.configuration, AppConfiguration())
        let reloaded = try RuleStore(configurationURL: url)
        XCTAssertEqual(reloaded.configuration, AppConfiguration())
    }

    private func temporaryRulesURL() throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root.appendingPathComponent("rules.json", isDirectory: false)
    }
}
