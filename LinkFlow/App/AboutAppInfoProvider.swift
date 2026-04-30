import AppKit
import Foundation

internal enum AboutAppInfoProvider {
    private static let defaultSummary =
        "LinkFlow 是一个极轻量级的 macOS 系统级 URL 编排器，负责把外部链接按规则分发到正确的浏览器和 Profile。"

    internal static func load(bundle: Bundle = .main) -> AboutAppInfo {
        AboutAppInfo(
            appName: appName(in: bundle),
            version: bundle.infoString(forKey: "CFBundleShortVersionString") ?? "1.0",
            build: bundle.infoString(forKey: "CFBundleVersion") ?? "1",
            summary: defaultSummary,
            iconAssetName: "AppIcon"
        )
    }

    private static func appName(in bundle: Bundle) -> String {
        if let displayName = bundle.infoString(forKey: "CFBundleDisplayName"), !displayName.isEmpty {
            return displayName
        }

        if let bundleName = bundle.infoString(forKey: "CFBundleName"), !bundleName.isEmpty {
            return bundleName
        }

        if let executableName = bundle.infoString(forKey: kCFBundleExecutableKey as String), !executableName.isEmpty {
            return executableName
        }

        return "LinkFlow"
    }
}

internal enum EmbeddedAppIconRenderer {
    private static let embeddedInsetFraction: CGFloat = 0.07
    private static let cornerRadiusFraction: CGFloat = 0.23

    internal static func makeImage(
        assetName: String = "AppIcon",
        size: CGSize
    ) -> NSImage? {
        guard let sourceImage = sourceImage(named: assetName) else {
            return nil
        }

        return makeImage(
            from: sourceImage,
            size: size,
            insetFraction: embeddedInsetFraction,
            cornerRadiusFraction: cornerRadiusFraction
        )
    }

    internal static func makeImage(
        from sourceImage: NSImage,
        size: CGSize,
        insetFraction: CGFloat,
        cornerRadiusFraction: CGFloat
    ) -> NSImage? {
        guard size.width > 0, size.height > 0 else {
            return nil
        }

        let sourceRect = NSRect(origin: .zero, size: sourceImage.size)
        guard !sourceRect.isEmpty else {
            return nil
        }

        let canvasRect = NSRect(origin: .zero, size: size)
        let clipRect = canvasRect.insetBy(
            dx: size.width * insetFraction,
            dy: size.height * insetFraction
        )
        let cornerRadius = min(clipRect.width, clipRect.height) * cornerRadiusFraction

        let renderedImage = NSImage(size: size)
        renderedImage.lockFocus()
        defer {
            renderedImage.unlockFocus()
        }

        NSColor.clear.setFill()
        canvasRect.fill()

        guard let graphicsContext = NSGraphicsContext.current else {
            return nil
        }

        graphicsContext.imageInterpolation = .high
        graphicsContext.cgContext.setShouldAntialias(true)

        let clipPath = NSBezierPath(
            roundedRect: clipRect,
            xRadius: cornerRadius,
            yRadius: cornerRadius
        )
        clipPath.addClip()
        sourceImage.draw(
            in: clipRect,
            from: sourceRect,
            operation: .sourceOver,
            fraction: 1
        )
        renderedImage.isTemplate = false
        return renderedImage
    }

    private static func sourceImage(named assetName: String) -> NSImage? {
        if let assetImage = NSImage(named: NSImage.Name(assetName)) {
            return assetImage
        }

        if let bundleImage = Bundle.main.image(forResource: NSImage.Name(assetName)) {
            return bundleImage
        }

        guard let applicationIcon = NSApplication.shared.applicationIconImage else {
            return nil
        }

        return applicationIcon.size == .zero ? nil : applicationIcon
    }
}

private extension Bundle {
    func infoString(forKey key: String) -> String? {
        object(forInfoDictionaryKey: key) as? String
    }
}
