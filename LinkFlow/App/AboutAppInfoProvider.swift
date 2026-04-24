import Foundation

internal enum AboutAppInfoProvider {
    private static let defaultSummary =
        "LinkFlow 是一个极轻量级的 macOS 系统级 URL 编排器，负责把外部链接按规则分发到正确的浏览器和 Profile。"

    internal static func load(bundle: Bundle = .main) -> AboutAppInfo {
        AboutAppInfo(
            appName: appName(in: bundle),
            version: bundle.infoString(forKey: "CFBundleShortVersionString") ?? "1.0",
            build: bundle.infoString(forKey: "CFBundleVersion") ?? "1",
            summary: defaultSummary,
            iconAssetName: "AppIcon"
        )
    }

    private static func appName(in bundle: Bundle) -> String {
        if let displayName = bundle.infoString(forKey: "CFBundleDisplayName"), !displayName.isEmpty {
            return displayName
        }

        if let bundleName = bundle.infoString(forKey: "CFBundleName"), !bundleName.isEmpty {
            return bundleName
        }

        if let executableName = bundle.infoString(forKey: kCFBundleExecutableKey as String), !executableName.isEmpty {
            return executableName
        }

        return "LinkFlow"
    }
}

private extension Bundle {
    func infoString(forKey key: String) -> String? {
        object(forInfoDictionaryKey: key) as? String
    }
}
