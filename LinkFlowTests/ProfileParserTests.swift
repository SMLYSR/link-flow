import XCTest
@testable import LinkFlow

final class ProfileParserTests: XCTestCase {
    private var temporaryDirectories: [URL] = []

    override func tearDownWithError() throws {
        for directory in temporaryDirectories {
            try? FileManager.default.removeItem(at: directory)
        }

        temporaryDirectories.removeAll()
        try super.tearDownWithError()
    }

    func testParsesNormalChromeProfiles() throws {
        let userDataDirectory = try makeTemporaryDirectory()
        try writeLocalState(
            in: userDataDirectory,
            contents: """
            {
              "profile": {
                "last_used": "Profile 1",
                "info_cache": {
                  "Profile 2": { "name": "Research" },
                  "Default": { "name": "Personal" },
                  "Profile 1": { "name": "Work" }
                }
              }
            }
            """
        )
        let parser = ProfileParser()

        let profiles = parser.profiles(in: userDataDirectory)

        XCTAssertEqual(profiles.map(\.id), ["Default", "Profile 1", "Profile 2"])
        XCTAssertEqual(profiles.map(\.displayName), ["Personal", "Work", "Research"])
        XCTAssertEqual(profiles.filter(\.isDefault).map(\.id), ["Profile 1"])
    }

    func testMissingLocalStateReturnsEmptyProfiles() throws {
        let userDataDirectory = try makeTemporaryDirectory()
        let parser = ProfileParser()

        XCTAssertTrue(parser.profiles(in: userDataDirectory).isEmpty)
    }

    func testInvalidJSONReturnsEmptyProfilesWithoutCrashing() throws {
        let userDataDirectory = try makeTemporaryDirectory()
        try writeLocalState(in: userDataDirectory, contents: "{ invalid json")
        let parser = ProfileParser()

        XCTAssertTrue(parser.profiles(in: userDataDirectory).isEmpty)
    }

    func testEdgeProfilePathUsesMicrosoftEdgeDirectory() throws {
        let homeDirectory = try makeTemporaryDirectory()
        let parser = ProfileParser(homeDirectory: homeDirectory)
        let localStateURL = try XCTUnwrap(parser.localStateURL(for: "com.microsoft.edgemac"))

        XCTAssertEqual(
            localStateURL.path,
            homeDirectory
                .appendingPathComponent("Library/Application Support/Microsoft Edge/Local State")
                .path
        )

        try FileManager.default.createDirectory(
            at: localStateURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data(
            """
            {
              "profile": {
                "last_used": "Default",
                "info_cache": {
                  "Default": { "name": "Edge Work" }
                }
              }
            }
            """.utf8
        ).write(to: localStateURL)

        XCTAssertEqual(
            parser.profiles(for: "com.microsoft.edgemac"),
            [BrowserProfile(id: "Default", displayName: "Edge Work", isDefault: true)]
        )
    }

    func testUnsupportedBrowserReturnsEmptyProfiles() {
        let parser = ProfileParser()

        XCTAssertTrue(parser.profiles(for: "company.thebrowser.Browser").isEmpty)
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        temporaryDirectories.append(directory)
        return directory
    }

    private func writeLocalState(in userDataDirectory: URL, contents: String) throws {
        try Data(contents.utf8).write(
            to: userDataDirectory.appendingPathComponent("Local State")
        )
    }
}
