import Foundation

/// 未命中规则时使用的兜底浏览器配置
internal struct FallbackConfig: Codable, Hashable {
    internal static let safariBrowserId = "com.apple.Safari"

    internal var fallbackBrowserId: String
    internal var fallbackProfileId: String?

    internal init(
        fallbackBrowserId: String = FallbackConfig.safariBrowserId,
        fallbackProfileId: String? = nil
    ) {
        self.fallbackBrowserId = fallbackBrowserId
        self.fallbackProfileId = fallbackProfileId
    }
}
