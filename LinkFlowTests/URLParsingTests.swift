import XCTest
@testable import LinkFlow

final class URLParsingTests: XCTestCase {
    func testUP01_standardHTTPSURLParsesCorrectly() {
        let parsed = URLParser.parse("https://github.com/user/repo")

        XCTAssertEqual(parsed?.scheme, "https")
        XCTAssertEqual(parsed?.host, "github.com")
        XCTAssertEqual(parsed?.path, "/user/repo")
        XCTAssertEqual(parsed?.fullDomain, "https://github.com")
    }

    func testUP02_queryItemsParseCorrectly() {
        let parsed = URLParser.parse("https://google.com/search?q=test&lang=zh")

        XCTAssertEqual(parsed?.queryItems?.count, 2)
        XCTAssertEqual(parsed?.queryItems?.first(where: { $0.name == "q" })?.value, "test")
        XCTAssertEqual(parsed?.queryItems?.first(where: { $0.name == "lang" })?.value, "zh")
    }

    func testUP03_chineseURLParsesWithoutCrash() {
        let parsed = URLParser.parse("https://zh.wikipedia.org/wiki/测试")

        XCTAssertEqual(parsed?.scheme, "https")
        XCTAssertEqual(parsed?.host, "zh.wikipedia.org")
        XCTAssertEqual(parsed?.path, "/wiki/测试")
    }

    func testUP04_percentEncodedPathDecodesAsExpected() {
        let parsed = URLParser.parse("https://example.com/path%20with%20spaces")

        XCTAssertEqual(parsed?.path, "/path with spaces")
    }

    func testUP05_emptyStringReturnsNil() {
        XCTAssertNil(URLParser.parse(""))
        XCTAssertNil(URLParser.parse("   "))
    }

    func testUP06_nonHTTPProtocolStillParses() {
        let parsed = URLParser.parse("ftp://files.example.com")

        XCTAssertEqual(parsed?.scheme, "ftp")
        XCTAssertEqual(parsed?.host, "files.example.com")
        XCTAssertEqual(parsed?.path, "/")
    }
}
