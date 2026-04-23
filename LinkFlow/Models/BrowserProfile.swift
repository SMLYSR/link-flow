import Foundation

/// 浏览器配置文件
internal struct BrowserProfile: Identifiable, Codable, Hashable {
    internal let id: String
    internal var displayName: String
    internal var isDefault: Bool

    internal init(id: String, displayName: String, isDefault: Bool = false) {
        self.id = id
        self.displayName = displayName
        self.isDefault = isDefault
    }
}
