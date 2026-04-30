import SwiftUI

internal struct AboutView: View {
    internal let appInfo: AboutAppInfo

    internal var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignTokens.spacingXL) {
                header
                summaryCard
            }
            .padding(DesignTokens.spacingXL)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowWindowBackground)
    }
}

private extension AboutView {
    @ViewBuilder
    var appIconView: some View {
        if let image = EmbeddedAppIconRenderer.makeImage(
            assetName: appInfo.iconAssetName,
            size: CGSize(width: 72, height: 72)
        ) {
            Image(nsImage: image)
                .interpolation(.high)
                .frame(width: 72, height: 72)
                .shadow(color: Color.linkFlowPaperShadow, radius: 10, y: 4)
        } else {
            Image(appInfo.iconAssetName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous))
                .shadow(color: Color.linkFlowPaperShadow, radius: 10, y: 4)
        }
    }

    var header: some View {
        HStack(alignment: .center, spacing: DesignTokens.spacingLG) {
            appIconView

            VStack(alignment: .leading, spacing: 6) {
                Text(appInfo.appName)
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.semibold)

                Text(appInfo.versionDescription)
                    .font(.system(.headline, design: .rounded))
                    .foregroundStyle(.secondary)
            }
        }
    }

    var summaryCard: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
            Text("产品简介")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)

            Text(appInfo.summary)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .linkFlowPaperCard()
    }
}
