import SwiftUI

internal struct SettingsSidebarItem: Identifiable, Hashable {
    internal let title: String
    internal let systemImageName: String
    internal let selection: SettingsSidebarSelection

    internal var id: SettingsSidebarSelection {
        selection
    }

    internal func activate(selection: inout SettingsSidebarSelection?) {
        selection = self.selection
    }
}

internal enum SettingsSidebarSelection: Hashable {
    case allRules
    case group(RuleGroup.ID)
    case general
    case about
}

internal struct SidebarView: View {
    internal let groups: [RuleGroup]
    @Binding internal var selection: SettingsSidebarSelection?

    internal var ruleItems: [SettingsSidebarItem] {
        let allRulesItem = SettingsSidebarItem(
            title: "全部规则",
            systemImageName: "list.bullet.rectangle",
            selection: .allRules
        )
        let groupItems = groups.map { group in
            SettingsSidebarItem(
                title: group.name,
                systemImageName: sidebarIconName(for: group),
                selection: .group(group.id)
            )
        }

        return [allRulesItem] + groupItems
    }

    internal var settingsItems: [SettingsSidebarItem] {
        [
            SettingsSidebarItem(
                title: "通用设置",
                systemImageName: "gearshape",
                selection: .general
            ),
            SettingsSidebarItem(
                title: "关于",
                systemImageName: "info.circle",
                selection: .about
            )
        ]
    }

    internal var body: some View {
        List {
            Section("规则") {
                ForEach(ruleItems) { item in
                    navigationRow(item)
                }

                if groups.isEmpty {
                    Text("自定义分组会显示在这里")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

            Section("设置") {
                ForEach(settingsItems) { item in
                    navigationRow(item)
                }
            }
        }
        .listStyle(.sidebar)
        .navigationTitle("LinkFlow")
    }

    private func navigationRow(_ item: SettingsSidebarItem) -> some View {
        Button {
            activate(item)
        } label: {
            Label(item.title, systemImage: item.systemImageName)
                .symbolRenderingMode(.monochrome)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(
                    isSelected(item.selection) ? Color.accentColor.opacity(0.14) : Color.clear,
                    in: RoundedRectangle(cornerRadius: DesignTokens.cornerRadius)
                )
        }
        .buttonStyle(.plain)
        .contentShape(Rectangle())
        .accessibilityIdentifier(sidebarAccessibilityIdentifier(for: item.selection))
    }

    private func activate(_ item: SettingsSidebarItem) {
        var nextSelection = selection
        item.activate(selection: &nextSelection)
        selection = nextSelection
    }

    private func isSelected(_ itemSelection: SettingsSidebarSelection) -> Bool {
        selection == itemSelection
    }

    private func sidebarIconName(for group: RuleGroup) -> String {
        group.icon.isEmpty ? "folder" : group.icon
    }

    private func sidebarAccessibilityIdentifier(for selection: SettingsSidebarSelection) -> String {
        switch selection {
        case .allRules:
            return "settings-sidebar-all-rules"
        case .general:
            return "settings-sidebar-general"
        case .about:
            return "settings-sidebar-about"
        case let .group(groupID):
            return "settings-sidebar-group-\(groupID.uuidString)"
        }
    }
}
