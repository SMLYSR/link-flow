import SwiftUI

internal enum SettingsSidebarSelection: Hashable {
    case allRules
    case group(RuleGroup.ID)
    case general
    case about
}

internal struct SidebarView: View {
    internal let groups: [RuleGroup]
    @Binding internal var selection: SettingsSidebarSelection?

    internal var body: some View {
        List(selection: $selection) {
            Section("规则") {
                navigationRow(
                    title: "全部规则",
                    systemImageName: "list.bullet.rectangle",
                    selection: .allRules
                )

                if groups.isEmpty {
                    Text("自定义分组会显示在这里")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(groups) { group in
                        navigationRow(
                            title: group.name,
                            systemImageName: sidebarIconName(for: group),
                            selection: .group(group.id)
                        )
                    }
                }
            }

            Section("设置") {
                navigationRow(
                    title: "通用设置",
                    systemImageName: "gearshape",
                    selection: .general
                )
                navigationRow(
                    title: "关于",
                    systemImageName: "info.circle",
                    selection: .about
                )
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("LinkFlow")
    }

    private func navigationRow(
        title: String,
        systemImageName: String,
        selection: SettingsSidebarSelection
    ) -> some View {
        Label(title, systemImage: systemImageName)
            .symbolRenderingMode(.monochrome)
            .tag(Optional(selection))
    }

    private func sidebarIconName(for group: RuleGroup) -> String {
        group.icon.isEmpty ? "folder" : group.icon
    }
}
