import SwiftUI

extension SettingsWindow {
    static func supportsRuleReordering(
        for selection: SettingsSidebarSelection?,
        displayedRuleCount: Int
    ) -> Bool {
        switch selection {
        case .general, .about:
            return false
        case .allRules, .group, nil:
            return displayedRuleCount > 1
        }
    }

    var navigationState: SettingsNavigationState {
        SettingsNavigationState(
            configuration: configuration,
            selection: selection
        )
    }

    var usesSettingsDetailLayout: Bool {
        Self.usesSettingsDetailLayout(for: selection)
    }

    var supportsRuleReordering: Bool {
        Self.supportsRuleReordering(
            for: selection,
            displayedRuleCount: navigationState.displayedRules.count
        )
    }

    var minimumResizableWindowWidth: CGFloat {
        Self.minimumResizableWindowWidth(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers
        )
    }

    var preferredInitialWindowWidth: CGFloat {
        Self.preferredInitialWindowWidth(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers
        )
    }

    internal var body: some View {
        GeometryReader { proxy in
            let metrics = responsiveMetrics(for: proxy.size.width)

            Group {
                if usesSettingsDetailLayout {
                    settingsResponsiveLayout(metrics: metrics)
                } else {
                    rulesResponsiveLayout(metrics: metrics)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color.linkFlowWindowBackground)
        }
        .frame(
            minWidth: minimumResizableWindowWidth,
            idealWidth: preferredInitialWindowWidth,
            minHeight: 560,
            idealHeight: 640
        )
        .onAppear {
            synchronizeEditorContext()
            if !supportsRuleReordering {
                isRuleReordering = false
            }
        }
        .onChange(of: selection) { newSelection in
            if case .group = newSelection {
                selectedRuleID = nil
            }
            isRuleReordering = false
            synchronizeEditorContext()
        }
        .onChange(of: configuration) { _ in
            if !supportsRuleReordering {
                isRuleReordering = false
            }
            synchronizeEditorContext()
        }
        .onChange(of: availableBrowsers) { _ in
            synchronizeEditorContext()
        }
        .onAppear(perform: onRefreshGeneralSettingsStatus)
        .toolbar {
            ToolbarItem(placement: .navigation) {
                sidebarToggleButton
            }
        }
    }

    static func usesSettingsDetailLayout(
        for selection: SettingsSidebarSelection?
    ) -> Bool {
        switch selection {
        case .general, .about:
            return true
        case .allRules, .group, nil:
            return false
        }
    }

    private func responsiveMetrics(for availableWidth: CGFloat) -> LayoutMetrics {
        Self.layoutMetrics(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers,
            availableWidth: availableWidth,
            isSidebarCollapsed: isSidebarCollapsed
        )
    }

    private var sidebarToggleButton: some View {
        Button {
            withAnimation(DesignTokens.animationDefault) {
                isSidebarCollapsed.toggle()
            }
        } label: {
            Image(systemName: isSidebarCollapsed ? "sidebar.left" : "sidebar.leading")
                .font(.system(size: 14, weight: .semibold))
        }
        .buttonStyle(.bordered)
        .symbolRenderingMode(.monochrome)
        .help(isSidebarCollapsed ? "展开左侧导航" : "收起左侧导航")
        .accessibilityIdentifier("settings-sidebar-toggle")
    }

    @ViewBuilder
    private func settingsResponsiveLayout(metrics: LayoutMetrics) -> some View {
        if isSidebarCollapsed {
            detailPane(metrics: metrics)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        } else {
            NavigationSplitView {
                sidebarColumn(metrics: metrics)
            } detail: {
                detailPane(metrics: metrics)
                    .frame(
                        minWidth: metrics.detailMinWidth,
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: .topLeading
                    )
                    .navigationTitle(navigationState.navigationTitle)
                    .navigationSplitViewColumnWidth(
                        min: metrics.detailMinWidth,
                        ideal: metrics.detailIdealWidth
                    )
            }
        }
    }

    @ViewBuilder
    private func rulesResponsiveLayout(metrics: LayoutMetrics) -> some View {
        if isSidebarCollapsed {
            collapsedRulesSplitView(metrics: metrics)
        } else {
            expandedRulesSplitView(metrics: metrics)
        }
    }

    private func collapsedRulesSplitView(metrics: LayoutMetrics) -> some View {
        NavigationSplitView {
            summaryColumn(metrics: metrics)
        } detail: {
            detailColumn(metrics: metrics)
        }
    }

    private func expandedRulesSplitView(metrics: LayoutMetrics) -> some View {
        NavigationSplitView {
            sidebarColumn(metrics: metrics)
        } content: {
            summaryColumn(metrics: metrics)
        } detail: {
            detailColumn(metrics: metrics)
        }
    }

    private func summaryColumn(metrics: LayoutMetrics) -> some View {
        ruleSummary(metrics: metrics)
            .navigationTitle(navigationState.navigationTitle)
            .frame(
                minWidth: metrics.summaryMinWidth,
                idealWidth: metrics.summaryIdealWidth,
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .topLeading
            )
            .navigationSplitViewColumnWidth(
                min: metrics.summaryMinWidth,
                ideal: metrics.summaryIdealWidth,
                max: metrics.summaryMaxWidth
            )
    }

    private func detailColumn(metrics: LayoutMetrics) -> some View {
        detailPane(metrics: metrics)
            .navigationTitle("详情")
            .frame(
                minWidth: metrics.detailMinWidth,
                idealWidth: metrics.detailIdealWidth,
                maxWidth: .infinity,
                maxHeight: .infinity,
                alignment: .topLeading
            )
            .navigationSplitViewColumnWidth(
                min: metrics.detailMinWidth,
                ideal: metrics.detailIdealWidth,
                max: metrics.detailMaxWidth
            )
    }

    private func sidebarColumn(metrics: LayoutMetrics) -> some View {
        SidebarView(
            groups: configuration.ruleGroups,
            selection: $selection
        )
        .navigationSplitViewColumnWidth(
            min: metrics.sidebarMinWidth,
            ideal: metrics.sidebarIdealWidth,
            max: metrics.sidebarMaxWidth
        )
    }

    private func ruleSummary(metrics: LayoutMetrics) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ruleSummaryHeader(metrics: metrics)

            Divider()

            if navigationState.displayedRules.isEmpty {
                emptyRulesState
            } else {
                RuleListView(
                    allRules: configuration.rules,
                    displayedRules: navigationState.displayedRules,
                    isReordering: isRuleReordering,
                    selectedRuleID: selectedRuleID,
                    onToggleRuleEnabled: onToggleRuleEnabled,
                    onSelectRule: selectRule(withID:),
                    onReorderRules: onReorderRules
                )
            }
        }
        .padding(metrics.contentPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowPanelBackground)
    }

    @ViewBuilder
    private func ruleSummaryHeader(metrics: LayoutMetrics) -> some View {
        if metrics.usesStackedRuleHeader {
            VStack(alignment: .leading, spacing: 12) {
                ruleSummaryTitle
                ruleSummaryActions
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                ruleSummaryTitle
                Spacer(minLength: 16)
                ruleSummaryActions
            }
        }
    }

    private var ruleSummaryTitle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(navigationState.navigationTitle)
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)
            Text(navigationState.summarySubtitle)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    private var ruleSummaryActions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) {
                ruleActionButtons
                ruleCountBadge
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) {
                    ruleActionButtons
                }

                HStack(spacing: 10) {
                    ruleCountBadge
                }
            }
        }
    }

    @ViewBuilder
    private var ruleActionButtons: some View {
        if supportsRuleReordering {
            Button {
                withAnimation(DesignTokens.animationDefault) {
                    isRuleReordering.toggle()
                }
            } label: {
                Label(
                    isRuleReordering ? "完成排序" : "调整顺序",
                    systemImage: isRuleReordering ? "checkmark.circle" : "arrow.up.arrow.down.circle"
                )
            }
            .modifier(RuleReorderingButtonStyleModifier(isActive: isRuleReordering))
            .symbolRenderingMode(.monochrome)
            .help(
                isRuleReordering
                    ? "结束规则排序模式"
                    : "进入规则排序模式后，可直接拖拽卡片调整优先级"
            )
        }

        if supportsGroupManagement {
            Button {
                startCreatingGroup()
            } label: {
                Label("新建分组", systemImage: "folder.badge.plus")
            }
            .buttonStyle(.bordered)
            .symbolRenderingMode(.monochrome)
        }

        if selectedGroup != nil {
            Button {
                startEditingSelectedGroup()
            } label: {
                Label("编辑分组", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(.bordered)
            .symbolRenderingMode(.monochrome)
        }

        if supportsRuleEditing {
            Button {
                startCreatingRule()
            } label: {
                Label("新建规则", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .symbolRenderingMode(.monochrome)
        }
    }

    private var ruleCountBadge: some View {
        Text("\(navigationState.displayedRules.count)")
            .font(.system(.title3, design: .rounded))
            .fontWeight(.semibold)
            .foregroundStyle(.secondary)
    }

}

private struct RuleReorderingButtonStyleModifier: ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
    }
}
