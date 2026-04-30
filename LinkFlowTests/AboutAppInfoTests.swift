import AppKit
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

    func testEmbeddedAppIconRendererMasksCornerPixelsAndKeepsCenterOpaque() throws {
        let image = try XCTUnwrap(
            EmbeddedAppIconRenderer.makeImage(
                from: Self.makeSolidImage(size: CGSize(width: 200, height: 200)),
                size: CGSize(width: 100, height: 100),
                insetFraction: 0.07,
                cornerRadiusFraction: 0.23
            )
        )

        let cornerAlpha = try XCTUnwrap(Self.alphaComponent(atX: 1, y: 1, in: image))
        let centerAlpha = try XCTUnwrap(Self.alphaComponent(atX: 50, y: 50, in: image))

        XCTAssertEqual(cornerAlpha, 0)
        XCTAssertGreaterThan(centerAlpha, 0)
    }

    func testEmbeddedAppIconRendererLeavesOuterInsetTransparent() throws {
        let image = try XCTUnwrap(
            EmbeddedAppIconRenderer.makeImage(
                from: Self.makeSolidImage(size: CGSize(width: 200, height: 200)),
                size: CGSize(width: 100, height: 100),
                insetFraction: 0.07,
                cornerRadiusFraction: 0.23
            )
        )

        let leadingEdgeAlpha = try XCTUnwrap(Self.alphaComponent(atX: 3, y: 50, in: image))
        let innerBodyAlpha = try XCTUnwrap(Self.alphaComponent(atX: 20, y: 50, in: image))

        XCTAssertEqual(leadingEdgeAlpha, 0)
        XCTAssertGreaterThan(innerBodyAlpha, 0)
    }
}

private extension AboutAppInfoTests {
    static func makeSolidImage(size: CGSize) -> NSImage {
        let image = NSImage(size: size)
        image.lockFocus()
        defer {
            image.unlockFocus()
        }

        NSColor.black.setFill()
        NSRect(origin: .zero, size: size).fill()
        return image
    }

    static func alphaComponent(atX pixelX: Int, y pixelY: Int, in image: NSImage) -> UInt8? {
        guard
            let tiffData = image.tiffRepresentation,
            let bitmap = NSBitmapImageRep(data: tiffData),
            pixelX >= 0,
            pixelY >= 0,
            pixelX < bitmap.pixelsWide,
            pixelY < bitmap.pixelsHigh
        else {
            return nil
        }

        return bitmap.colorAt(x: pixelX, y: pixelY)?.alphaComponent == 0 ? 0 : 255
    }
}
