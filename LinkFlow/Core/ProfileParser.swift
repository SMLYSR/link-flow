import Foundation

/// 解析 Chromium 系浏览器的 Local State Profile 信息
internal struct ProfileParser: BrowserProfileParsing {
    private enum BrowserId {
        static let chrome = "com.google.Chrome"
        static let edge = "com.microsoft.edgemac"
        static let brave = "com.brave.Browser"
    }

    private let fileManager: FileManager
    private let homeDirectory: URL

    internal init(
        fileManager: FileManager = .default,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.fileManager = fileManager
        self.homeDirectory = homeDirectory
    }

    internal func profiles(for browserId: String) -> [BrowserProfile] {
        guard let userDataDirectory = userDataDirectory(for: browserId) else {
            return []
        }

        return profiles(in: userDataDirectory)
    }

    internal func profiles(in userDataDirectory: URL) -> [BrowserProfile] {
        let localStateURL = userDataDirectory.appendingPathComponent("Local State")
        guard fileManager.fileExists(atPath: localStateURL.path),
              let data = try? Data(contentsOf: localStateURL),
              let localState = try? JSONDecoder().decode(LocalState.self, from: data),
              let infoCache = localState.profile?.infoCache else {
            return []
        }

        return infoCache
            .map { profileId, entry in
                BrowserProfile(
                    id: profileId,
                    displayName: displayName(for: entry, fallback: profileId),
                    isDefault: localState.profile?.lastUsed == profileId
                )
            }
            .sorted { lhs, rhs in
                Self.profileSortKey(lhs.id) < Self.profileSortKey(rhs.id)
            }
    }

    internal func localStateURL(for browserId: String) -> URL? {
        userDataDirectory(for: browserId)?.appendingPathComponent("Local State")
    }

    private func userDataDirectory(for browserId: String) -> URL? {
        switch browserId {
        case BrowserId.chrome:
            return homeDirectory
                .appendingPathComponent("Library/Application Support/Google/Chrome")
        case BrowserId.edge:
            return homeDirectory
                .appendingPathComponent("Library/Application Support/Microsoft Edge")
        case BrowserId.brave:
            return homeDirectory
                .appendingPathComponent("Library/Application Support/BraveSoftware/Brave-Browser")
        default:
            return nil
        }
    }

    private func displayName(for entry: ProfileEntry, fallback: String) -> String {
        guard let name = entry.name,
              name.isEmpty == false else {
            return fallback
        }

        return name
    }

    private static func profileSortKey(_ profileId: String) -> ProfileSortKey {
        if profileId == "Default" {
            return ProfileSortKey(priority: 0, number: 0, rawValue: profileId)
        }

        if profileId.hasPrefix("Profile "),
           let number = Int(profileId.dropFirst("Profile ".count)) {
            return ProfileSortKey(priority: 1, number: number, rawValue: profileId)
        }

        return ProfileSortKey(priority: 2, number: 0, rawValue: profileId)
    }
}

private struct LocalState: Decodable {
    let profile: ProfileSection?
}

private struct ProfileSection: Decodable {
    let infoCache: [String: ProfileEntry]?
    let lastUsed: String?

    private enum CodingKeys: String, CodingKey {
        case infoCache = "info_cache"
        case lastUsed = "last_used"
    }
}

private struct ProfileEntry: Decodable {
    let name: String?
}

private struct ProfileSortKey: Comparable {
    let priority: Int
    let number: Int
    let rawValue: String

    static func < (lhs: ProfileSortKey, rhs: ProfileSortKey) -> Bool {
        if lhs.priority != rhs.priority {
            return lhs.priority < rhs.priority
        }

        if lhs.number != rhs.number {
            return lhs.number < rhs.number
        }

        return lhs.rawValue < rhs.rawValue
    }
}
