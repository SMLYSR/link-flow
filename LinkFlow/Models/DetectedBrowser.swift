import Foundation

/// 系统中可用于分发 URL 的浏览器
internal struct DetectedBrowser: Identifiable, Codable, Hashable {
    internal let id: String
    internal var name: String
    internal var path: URL
    internal var icon: Data?
    internal var profiles: [BrowserProfile]

    internal init(
        id: String,
        name: String,
        path: URL,
        icon: Data? = nil,
        profiles: [BrowserProfile] = []
    ) {
        self.id = id
        self.name = name
        self.path = path
        self.icon = icon
        self.profiles = profiles
    }
}
