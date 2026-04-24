import Foundation

internal extension AppDelegate {
    func browserName(for browserId: String) -> String {
        if let browser = availableBrowsers.first(where: { $0.id == browserId }) {
            return browser.name
        }

        if let browser = installedBrowserResolver.browser(for: browserId) {
            return browser.name
        }

        if browserId == FallbackConfig.safariBrowserId {
            return "Safari"
        }

        return browserId
    }

    func publishCurrentConfiguration(_ configuration: AppConfiguration) {
        if Thread.isMainThread {
            currentConfiguration = configuration
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.currentConfiguration = configuration
        }
    }

    func publishFallbackResolution(_ resolution: FallbackResolver.Resolution) {
        if Thread.isMainThread {
            fallbackResolution = resolution
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.fallbackResolution = resolution
        }
    }

    func publishDefaultBrowserResolution(_ resolution: DefaultBrowserManager.Resolution) {
        if Thread.isMainThread {
            defaultBrowserResolution = resolution
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.defaultBrowserResolution = resolution
        }
    }

    func publishLaunchAtLoginResolution(_ resolution: LaunchAtLoginManager.Resolution) {
        if Thread.isMainThread {
            launchAtLoginResolution = resolution
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.launchAtLoginResolution = resolution
        }
    }

    func publishLastReceivedURL(_ rawURLString: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastReceivedURL = rawURLString
        }
    }

    func publishAvailableBrowsers(_ browsers: [DetectedBrowser]) {
        if Thread.isMainThread {
            availableBrowsers = browsers
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.availableBrowsers = browsers
        }
    }
}
