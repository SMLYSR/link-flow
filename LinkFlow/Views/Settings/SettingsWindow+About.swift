import SwiftUI

extension SettingsWindow {
    var aboutOverviewPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(navigationState.navigationTitle)
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.semibold)
                Text(navigationState.summarySubtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                detailMetric(
                    title: "应用名称",
                    value: aboutAppInfo.appName,
                    systemImageName: "app.badge"
                )
                detailMetric(
                    title: "版本",
                    value: aboutAppInfo.versionDescription,
                    systemImageName: "number"
                )
                detailMetric(
                    title: "定位",
                    value: "系统级 URL 编排器",
                    systemImageName: "arrow.triangle.branch"
                )
            }

            Spacer()
        }
        .padding(DesignTokens.spacingXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowPanelBackground)
    }
}
