import SwiftUI

internal struct RuleEditorView: View {
    internal let availableBrowsers: [DetectedBrowser]
    internal let groups: [RuleGroup]
    @Binding internal var draft: RuleEditorDraft
    internal let isSaving: Bool
    internal let errorMessage: String?
    internal let onSave: () -> Void

    private var browserOptions: [BrowserOption] {
        let availableOptions = availableBrowsers.map { browser in
            BrowserOption(id: browser.id, name: browser.name)
        }

        guard availableOptions.contains(where: { $0.id == draft.targetBrowserId }) == false,
              !draft.targetBrowserId.isEmpty else {
            return availableOptions
        }

        return availableOptions + [BrowserOption(id: draft.targetBrowserId, name: draft.targetBrowserId)]
    }

    private var selectedBrowser: DetectedBrowser? {
        availableBrowsers.first { $0.id == draft.targetBrowserId }
    }

    @State private var testURL = ""

    internal var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                formCard
                saveSection
            }
            .padding(DesignTokens.spacingXL)
        }
        .background(Color.linkFlowWindowBackground)
        .onChange(of: draft.targetBrowserId) { _ in
            draft.reconcileSelection(availableBrowsers: availableBrowsers)
        }
    }
}

private extension RuleEditorView {
    var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(draft.ruleID == nil ? "新建规则" : "编辑规则")
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)
            Text("配置名称、匹配方式、目标浏览器、Profile 与分组。")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    var formCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            formField(title: "名称") {
                TextField("例如：GitHub PR", text: $draft.name)
                    .textFieldStyle(.roundedBorder)
            }

            formField(title: "匹配模式") {
                Picker("匹配模式", selection: $draft.matchMode) {
                    Text("前缀").tag(RoutingRule.MatchMode.prefix)
                    Text("正则").tag(RoutingRule.MatchMode.regex)
                }
                .pickerStyle(.segmented)
            }

            formField(title: "模式串") {
                VStack(alignment: .leading, spacing: 8) {
                    TextField(
                        draft.matchMode == .prefix
                            ? "https://github.com/"
                            : ".*test.*",
                        text: $draft.pattern,
                        axis: .vertical
                    )
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...4)
                    .overlay {
                        RoundedRectangle(cornerRadius: DesignTokens.spacingSM - 2, style: .continuous)
                            .stroke(patternBorderColor, lineWidth: DesignTokens.borderWidth)
                    }

                    if let regexMessage = regexValidationMessage {
                        Label(regexMessage, systemImage: "exclamationmark.circle")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.red)
                    } else if draft.matchMode == .regex {
                        Label("正则语法有效，可继续保存或测试 URL。", systemImage: "checkmark.circle")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.green)
                    }
                }
            }

            formField(title: "目标浏览器") {
                Picker("目标浏览器", selection: $draft.targetBrowserId) {
                    ForEach(browserOptions) { option in
                        Text(option.name).tag(option.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            formField(title: "Profile") {
                Picker(
                    "Profile",
                    selection: Binding(
                        get: { draft.targetProfileId ?? "" },
                        set: { newValue in
                            draft.targetProfileId = newValue.isEmpty ? nil : newValue
                        }
                    )
                ) {
                    Text(profilePlaceholderTitle).tag("")

                    ForEach(selectedBrowser?.profiles ?? []) { profile in
                        Text(profile.displayName).tag(profile.id)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
                .disabled((selectedBrowser?.profiles.isEmpty) != false)
            }

            formField(title: "分组") {
                Picker("分组", selection: $draft.groupID) {
                    Text("未分组").tag(Optional<RuleGroup.ID>.none)

                    ForEach(groups) { group in
                        Text(group.name).tag(Optional(group.id))
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            testURLSection
        }
        .padding(20)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous)
                .stroke(Color.linkFlowCardBorder, lineWidth: DesignTokens.borderWidth)
        )
    }

    var saveSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
            if let errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.red)
            }

            HStack {
                Spacer(minLength: 0)

                Button(action: onSave) {
                    if isSaving {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text(draft.ruleID == nil ? "创建规则" : "保存更改")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!draft.isSaveEnabled || browserOptions.isEmpty || isSaving)
            }
        }
    }

    var profilePlaceholderTitle: String {
        if selectedBrowser?.profiles.isEmpty == false {
            return "浏览器默认"
        }

        return "当前浏览器不提供可选 Profile"
    }

    var regexValidationMessage: String? {
        draft.matchMode == .regex ? draft.regexValidation.message : nil
    }

    var patternBorderColor: Color {
        guard draft.matchMode == .regex else {
            return Color.clear
        }

        return draft.regexValidation.isValid ? Color.green.opacity(0.45) : Color.red.opacity(0.7)
    }

    var testURLFeedback: RuleEditorDraft.TestURLFeedback? {
        draft.testURLFeedback(for: testURL)
    }

    @ViewBuilder
    var testURLSection: some View {
        if draft.matchMode == .regex {
            formField(title: "测试 URL") {
                VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
                    TextField(
                        "输入一个 URL，立即查看当前正则是否会命中",
                        text: $testURL,
                        axis: .vertical
                    )
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(2...3)

                    if let testURLFeedback {
                        Label(
                            testURLFeedback.message,
                            systemImage: testURLFeedback.isMatch ? "checkmark.circle" : "xmark.circle"
                        )
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(testURLFeedback.isMatch ? .green : .secondary)
                    } else {
                        Text("输入测试 URL 后会在这里显示匹配结果。")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    func formField<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Text(title)
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
            content()
        }
    }
}

private extension RuleEditorView {
    struct BrowserOption: Identifiable {
        let id: String
        let name: String
    }
}
