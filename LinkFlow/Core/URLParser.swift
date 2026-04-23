import Foundation

/// 基于 URLComponents 的容错解析器
internal enum URLParser {
    internal static func parse(_ rawURLString: String) -> ParsedURL? {
        let normalizedInput = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard normalizedInput.isEmpty == false else {
            return nil
        }

        if let parsedURL = parseWithURLComponents(
            candidate: normalizedInput,
            originalString: rawURLString
        ) {
            return parsedURL
        }

        // 首次失败后尝试编码容错，覆盖空格、中文等字符场景。
        guard let encodedCandidate = normalizedInput.addingPercentEncoding(
            withAllowedCharacters: .urlFragmentAllowed
        ) else {
            return nil
        }

        return parseWithURLComponents(
            candidate: encodedCandidate,
            originalString: rawURLString
        )
    }

    private static func parseWithURLComponents(
        candidate: String,
        originalString: String
    ) -> ParsedURL? {
        guard let components = URLComponents(string: candidate),
              let scheme = components.scheme?.lowercased(),
              let host = components.host?.lowercased(),
              scheme.isEmpty == false,
              host.isEmpty == false else {
            return nil
        }

        let parsedPath = components.path.isEmpty ? "/" : components.path
        let parsedQueryItems = components.queryItems?.isEmpty == true
            ? nil
            : components.queryItems
        let fullDomain = "\(scheme)://\(host)"

        return ParsedURL(
            originalString: originalString,
            scheme: scheme,
            host: host,
            path: parsedPath,
            queryItems: parsedQueryItems,
            fullDomain: fullDomain
        )
    }
}
