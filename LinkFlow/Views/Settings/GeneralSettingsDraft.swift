import Foundation

internal struct GeneralSettingsDraft: Equatable {
    internal static let recentURLLimitRange = 1...200

    internal var fallbackBrowserId: String
    internal var fallbackProfileId: String?
    internal var isInterceptionEnabled: Bool
    internal var recentURLLimit: Int

    internal init(
        fallbackBrowserId: String,
        fallbackProfileId: String? = nil,
        isInterceptionEnabled: Bool,
        recentURLLimit: Int
    ) {
        self.fallbackBrowserId = fallbackBrowserId
        self.fallbackProfileId = fallbackProfileId
        self.isInterceptionEnabled = isInterceptionEnabled
        self.recentURLLimit = recentURLLimit
    }

    internal static func makeDraft(
        configuration: AppConfiguration,
        availableBrowsers: [DetectedBrowser]
    ) -> GeneralSettingsDraft {
        var draft = GeneralSettingsDraft(
            fallbackBrowserId: configuration.fallback.fallbackBrowserId,
            fallbackProfileId: configuration.fallback.fallbackProfileId,
            isInterceptionEnabled: configuration.isInterceptionEnabled,
            recentURLLimit: configuration.recentURLLimit
        )
        draft.reconcileSelection(availableBrowsers: availableBrowsers)
        return draft
    }

    internal static func synchronizedDraft(
        currentDraft: GeneralSettingsDraft?,
        configuration: AppConfiguration,
        availableBrowsers: [DetectedBrowser]
    ) -> GeneralSettingsDraft {
        let persistedDraft = makeDraft(
            configuration: configuration,
            availableBrowsers: availableBrowsers
        )

        guard var currentDraft else {
            return persistedDraft
        }

        guard currentDraft != persistedDraft else {
            return persistedDraft
        }

        currentDraft.reconcileSelection(availableBrowsers: availableBrowsers)
        return currentDraft
    }

    internal var normalizedFallbackProfileID: String? {
        guard let fallbackProfileId, !fallbackProfileId.isEmpty else {
            return nil
        }

        return fallbackProfileId
    }

    internal var normalizedRecentURLLimit: Int {
        min(max(recentURLLimit, Self.recentURLLimitRange.lowerBound), Self.recentURLLimitRange.upperBound)
    }

    internal var isSaveEnabled: Bool {
        !fallbackBrowserId.isEmpty
    }

    internal mutating func selectFallbackBrowser(
        _ browserID: String,
        availableBrowsers: [DetectedBrowser]
    ) {
        fallbackBrowserId = browserID
        reconcileSelection(availableBrowsers: availableBrowsers)
    }

    internal mutating func reconcileSelection(availableBrowsers: [DetectedBrowser]) {
        if let browser = selectedBrowser(in: availableBrowsers) {
            if browser.profiles.contains(where: { $0.id == fallbackProfileId }) == false {
                fallbackProfileId = browser.profiles.first(where: \.isDefault)?.id
            }
        } else if let firstAvailableBrowser = availableBrowsers.first {
            fallbackBrowserId = firstAvailableBrowser.id
            fallbackProfileId = firstAvailableBrowser.profiles.first(where: \.isDefault)?.id
        } else {
            fallbackProfileId = nil
        }

        recentURLLimit = normalizedRecentURLLimit
    }

    internal func availableProfiles(in availableBrowsers: [DetectedBrowser]) -> [BrowserProfile] {
        selectedBrowser(in: availableBrowsers)?.profiles ?? []
    }

    internal func applying(to configuration: AppConfiguration) -> AppConfiguration {
        var updatedConfiguration = configuration
        updatedConfiguration.fallback = FallbackConfig(
            fallbackBrowserId: fallbackBrowserId,
            fallbackProfileId: normalizedFallbackProfileID
        )
        updatedConfiguration.isInterceptionEnabled = isInterceptionEnabled
        updatedConfiguration.recentURLLimit = normalizedRecentURLLimit
        return updatedConfiguration
    }

    private func selectedBrowser(in availableBrowsers: [DetectedBrowser]) -> DetectedBrowser? {
        availableBrowsers.first(where: { $0.id == fallbackBrowserId })
    }
}
