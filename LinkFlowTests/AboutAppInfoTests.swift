import XCTest
@testable import LinkFlow

final class AboutAppInfoTests: XCTestCase {
    func testVersionDescriptionIncludesBuildNumberWhenPresent() {
        let info = AboutAppInfo(
            appName: "LinkFlow",
            version: "1.0",
            build: "42",
            summary: "summary",
            iconAssetName: "AppIcon"
        )

        XCTAssertEqual(info.versionDescription, "版本 1.0 (Build 42)")
    }

    func testVersionDescriptionFallsBackToVersionOnlyWhenBuildMissing() {
        let info = AboutAppInfo(
            appName: "LinkFlow",
            version: "1.0",
            build: "",
            summary: "summary",
            iconAssetName: "AppIcon"
        )

        XCTAssertEqual(info.versionDescription, "版本 1.0")
    }
}
