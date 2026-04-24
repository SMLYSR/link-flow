import Foundation

internal struct AboutAppInfo: Equatable {
    internal let appName: String
    internal let version: String
    internal let build: String
    internal let summary: String
    internal let iconAssetName: String

    internal var versionDescription: String {
        guard !build.isEmpty else {
            return "版本 \(version)"
        }

        return "版本 \(version) (Build \(build))"
    }
}
