import Foundation

/// URL 解析结果（运行时模型，不持久化）
internal struct ParsedURL: Hashable {
    internal let originalString: String
    internal let scheme: String
    internal let host: String
    internal let path: String
    internal let queryItems: [URLQueryItem]?
    internal let fullDomain: String
}
