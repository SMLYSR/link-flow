import SwiftUI

internal struct LinkFlowPaperCardModifier: ViewModifier {
    internal let cornerRadius: CGFloat
    internal let fillColor: Color
    internal let borderColor: Color
    internal let shadowColor: Color

    internal func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        content
            .background(
                shape
                    .fill(fillColor)
                    .overlay(
                        shape
                            .stroke(Color.linkFlowInsetHighlight, lineWidth: DesignTokens.borderWidth)
                            .padding(DesignTokens.insetBorderPadding)
                    )
            )
            .overlay(
                shape
                    .stroke(borderColor, lineWidth: DesignTokens.borderWidth)
            )
            .shadow(
                color: shadowColor,
                radius: DesignTokens.paperShadowRadius,
                y: DesignTokens.paperShadowYOffset
            )
    }
}

internal extension View {
    func linkFlowPaperCard(
        cornerRadius: CGFloat = DesignTokens.cornerRadiusLG,
        fillColor: Color = .linkFlowCardBackground,
        borderColor: Color = .linkFlowCardBorder,
        shadowColor: Color = .linkFlowPaperShadow
    ) -> some View {
        modifier(
            LinkFlowPaperCardModifier(
                cornerRadius: cornerRadius,
                fillColor: fillColor,
                borderColor: borderColor,
                shadowColor: shadowColor
            )
        )
    }

    func linkFlowMonochromeSymbol(_ color: Color = .secondary) -> some View {
        symbolRenderingMode(.monochrome)
            .foregroundStyle(color)
    }
}
