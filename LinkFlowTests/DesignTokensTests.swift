import XCTest
@testable import LinkFlow

final class DesignTokensTests: XCTestCase {
    func testSpacingTokensMatchProductSpec() {
        XCTAssertEqual(DesignTokens.spacingXS, 4)
        XCTAssertEqual(DesignTokens.spacingSM, 8)
        XCTAssertEqual(DesignTokens.spacingMD, 12)
        XCTAssertEqual(DesignTokens.spacingLG, 16)
        XCTAssertEqual(DesignTokens.spacingXL, 24)
    }

    func testCornerRadiusAndBorderTokensMatchProductSpec() {
        XCTAssertEqual(DesignTokens.cornerRadius, 8)
        XCTAssertEqual(DesignTokens.cornerRadiusLG, 12)
        XCTAssertEqual(DesignTokens.borderWidth, 1)
    }

    func testNotionSurfaceTokensRemainStable() {
        XCTAssertEqual(DesignTokens.insetBorderPadding, 1)
        XCTAssertEqual(DesignTokens.paperShadowRadius, 12)
        XCTAssertEqual(DesignTokens.paperShadowYOffset, 4)
    }
}
