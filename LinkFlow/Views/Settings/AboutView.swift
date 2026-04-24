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
        }
        .background(Color.linkFlowWindowBackground)
    }
}

private extension AboutView {
    var header: some View {
        HStack(alignment: .center, spacing: DesignTokens.spacingLG) {
            Image(appInfo.iconAssetName)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 4)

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
        .background(Color.linkFlowCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous)
                .stroke(Color.linkFlowCardBorder, lineWidth: DesignTokens.borderWidth)
        )
    }
}
