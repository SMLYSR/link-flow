import SwiftUI

internal struct RuleGroupEditorView: View {
    internal let ruleCount: Int
    @Binding internal var draft: RuleGroupEditorDraft
    internal let usesCompactLayout: Bool
    internal let isSaving: Bool
    internal let errorMessage: String?
    internal let onSave: () -> Void
    internal let onDelete: () -> Void

    @State private var isShowingDeleteConfirmation = false

    internal var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: usesCompactLayout ? 16 : 18) {
                header
                formCard
                actionSection
            }
            .padding(usesCompactLayout ? DesignTokens.spacingLG : DesignTokens.spacingXL)
        }
        .background(Color.linkFlowWindowBackground)
        .alert(
            "删除分组？",
            isPresented: $isShowingDeleteConfirmation
        ) {
            Button("删除", role: .destructive, action: onDelete)
            Button("取消", role: .cancel) {}
        } message: {
            Text(deleteConfirmationMessage)
        }
    }
}

private extension RuleGroupEditorView {
    var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(draft.groupID == nil ? "新建分组" : "编辑分组")
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)
            Text("设置分组名称与 SF Symbol 图标。删除分组不会删除规则。")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    var formCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            formField(title: "名称") {
                TextField("例如：开发", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
            }

            formField(title: "图标") {
                VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
                    HStack(spacing: DesignTokens.spacingMD) {
                        Image(systemName: draft.normalizedIcon)
                            .font(.system(size: 18, weight: .medium))
                            .frame(width: 36, height: 36)
                            .linkFlowMonochromeSymbol(.accentColor)
                            .linkFlowPaperCard(
                                cornerRadius: DesignTokens.cornerRadius,
                                shadowColor: Color.linkFlowPaperShadow.opacity(0.6)
                            )

                        TextField("例如：hammer", text: $draft.icon)
                            .textFieldStyle(.roundedBorder)
                    }

                    Text("可直接输入 SF Symbol 名称，留空时会回退到 folder。")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)

                    iconSuggestions
                }
            }

            if usesCompactLayout {
                VStack(spacing: DesignTokens.spacingMD) {
                    statCard(
                        title: "分组内规则",
                        value: "\(ruleCount)",
                        systemImageName: "list.bullet"
                    )
                    statCard(
                        title: "删除后的结果",
                        value: ruleCount == 0 ? "仅删除分组" : "规则保留未分组",
                        systemImageName: "tray"
                    )
                }
            } else {
                HStack(spacing: DesignTokens.spacingMD) {
                    statCard(
                        title: "分组内规则",
                        value: "\(ruleCount)",
                        systemImageName: "list.bullet"
                    )
                    statCard(
                        title: "删除后的结果",
                        value: ruleCount == 0 ? "仅删除分组" : "规则保留未分组",
                        systemImageName: "tray"
                    )
                }
            }
        }
        .padding(usesCompactLayout ? 16 : 20)
        .linkFlowPaperCard()
    }

    var iconSuggestions: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Text("常用图标")
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [
                GridItem(.adaptive(minimum: 96), spacing: DesignTokens.spacingSM, alignment: .leading)
            ], alignment: .leading, spacing: DesignTokens.spacingSM) {
                ForEach(Self.suggestedIcons, id: \.self) { iconName in
                    if iconName == draft.normalizedIcon {
                        Button {
                            draft.icon = iconName
                        } label: {
                            Label(iconName, systemImage: iconName)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.borderedProminent)
                        .symbolRenderingMode(.monochrome)
                    } else {
                        Button {
                            draft.icon = iconName
                        } label: {
                            Label(iconName, systemImage: iconName)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.bordered)
                        .symbolRenderingMode(.monochrome)
                    }
                }
            }
        }
    }

    var actionSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
            if let errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.red)
            }

            if usesCompactLayout {
                VStack(alignment: .leading, spacing: 10) {
                    if draft.groupID != nil {
                        Button(role: .destructive) {
                            isShowingDeleteConfirmation = true
                        } label: {
                            Text("删除分组")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isSaving)
                    }

                    Button(action: onSave) {
                        if isSaving {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text(draft.groupID == nil ? "创建分组" : "保存更改")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!draft.isSaveEnabled || isSaving)
                }
            } else {
                HStack {
                    if draft.groupID != nil {
                        Button(role: .destructive) {
                            isShowingDeleteConfirmation = true
                        } label: {
                            Text("删除分组")
                        }
                        .buttonStyle(.bordered)
                        .disabled(isSaving)
                    }

                    Spacer(minLength: 0)

                    Button(action: onSave) {
                        if isSaving {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text(draft.groupID == nil ? "创建分组" : "保存更改")
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!draft.isSaveEnabled || isSaving)
                }
            }
        }
    }

    var deleteConfirmationMessage: String {
        if ruleCount == 0 {
            return "这个分组会被删除，现有规则不会受到影响。"
        }

        return "删除后，\(ruleCount) 条规则会保留，但不再属于任何分组。"
    }

    func formField<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Text(title)
                .font(.system(.headline, design: .rounded))
            content()
        }
    }

    func statCard(title: String, value: String, systemImageName: String) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Label(title, systemImage: systemImageName)
                .font(.system(.footnote, design: .rounded))
                .foregroundStyle(.secondary)

            Text(value)
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .linkFlowPaperCard(
            shadowColor: Color.linkFlowPaperShadow.opacity(0.65)
        )
    }

    static let suggestedIcons = [
        "folder",
        "hammer",
        "briefcase",
        "person.2",
        "message",
        "chart.line.uptrend.xyaxis",
        "globe",
        "graduationcap"
    ]
}
