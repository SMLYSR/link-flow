import Combine
import Foundation

/// 规则配置持久化存储
internal final class RuleStore: ObservableObject {
    internal enum ValidationError: Error, Equatable {
        case invalidRegex(ruleId: UUID, ruleName: String, pattern: String)
    }

    internal static let defaultRecentLimit = AppConfiguration.defaultRecentURLLimit

    @Published internal private(set) var configuration: AppConfiguration
    internal let configurationDidChange = PassthroughSubject<AppConfiguration, Never>()

    private let configurationURL: URL
    private let recentLimit: Int
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    internal init(
        configurationURL: URL = RuleStore.defaultConfigurationURL(),
        recentLimit: Int = RuleStore.defaultRecentLimit
    ) throws {
        self.configurationURL = configurationURL
        self.recentLimit = recentLimit
        self.encoder = JSONEncoder()
        self.decoder = JSONDecoder()
        self.configuration = AppConfiguration()

        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        try load()
    }

    internal static func defaultConfigurationURL() -> URL {
        let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        )[0]

        return applicationSupport
            .appendingPathComponent("LinkFlow", isDirectory: true)
            .appendingPathComponent("rules.json", isDirectory: false)
    }

    internal func load() throws {
        guard FileManager.default.fileExists(atPath: configurationURL.path) else {
            configuration = AppConfiguration()
            try save(configuration)
            return
        }

        let data = try Data(contentsOf: configurationURL)
        guard !data.isEmpty else {
            configuration = AppConfiguration()
            try save(configuration)
            return
        }

        configuration = try decoder.decode(AppConfiguration.self, from: data)
    }

    internal func save(_ newConfiguration: AppConfiguration) throws {
        try validate(newConfiguration)
        let normalized = normalizedConfiguration(newConfiguration)
        try write(normalized)
        configuration = normalized
        configurationDidChange.send(normalized)
    }

    internal func update(_ mutate: (inout AppConfiguration) -> Void) throws {
        var draft = configuration
        mutate(&draft)
        try save(draft)
    }

    internal func addRecentURL(_ recentURL: RecentURL) throws {
        try update { draft in
            draft.recentURLs.append(recentURL)
        }
    }

    private func normalizedConfiguration(_ configuration: AppConfiguration) -> AppConfiguration {
        var normalized = configuration
        normalized.recentURLLimit = max(1, normalized.recentURLLimit)

        let effectiveRecentLimit = min(recentLimit, normalized.recentURLLimit)
        if normalized.recentURLs.count > effectiveRecentLimit {
            normalized.recentURLs = Array(normalized.recentURLs.suffix(effectiveRecentLimit))
        }

        return normalized
    }

    private func validate(_ configuration: AppConfiguration) throws {
        for rule in configuration.rules where rule.matchMode == .regex {
            do {
                _ = try Regex(rule.pattern)
            } catch {
                throw ValidationError.invalidRegex(
                    ruleId: rule.id,
                    ruleName: rule.name,
                    pattern: rule.pattern
                )
            }
        }
    }

    private func write(_ configuration: AppConfiguration) throws {
        let directory = configurationURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )

        let data = try encoder.encode(configuration)
        try data.write(to: configurationURL, options: .atomic)
    }
}
