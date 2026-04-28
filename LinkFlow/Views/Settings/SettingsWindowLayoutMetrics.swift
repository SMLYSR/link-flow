import SwiftUI

extension SettingsWindow {
    private struct LayoutTextCollections {
        let sidebarTexts: [String]
        let ruleTexts: [String]
        let detailTexts: [String]
    }

    private struct ComputedColumnWidths {
        let sidebarMinWidth: CGFloat
        let sidebarIdealWidth: CGFloat
        let sidebarMaxWidth: CGFloat
        let summaryMinWidth: CGFloat
        let summaryIdealWidth: CGFloat
        let summaryMaxWidth: CGFloat
        let detailMinWidth: CGFloat
        let detailIdealWidth: CGFloat
        let detailMaxWidth: CGFloat
    }

    internal enum LayoutWidthClass: Equatable {
        case wide
        case regular
        case compact
    }

    internal struct LayoutMetrics: Equatable {
        internal let widthClass: LayoutWidthClass
        internal let isSidebarCollapsed: Bool
        internal let sidebarMinWidth: CGFloat
        internal let sidebarIdealWidth: CGFloat
        internal let sidebarMaxWidth: CGFloat
        internal let summaryMinWidth: CGFloat
        internal let summaryIdealWidth: CGFloat
        internal let summaryMaxWidth: CGFloat
        internal let detailMinWidth: CGFloat
        internal let detailIdealWidth: CGFloat
        internal let detailMaxWidth: CGFloat
        internal let contentPadding: CGFloat
        internal let cardPadding: CGFloat
        internal let usesStackedRuleHeader: Bool
        internal let usesCompactDetailLayout: Bool

        internal var rulesWindowMinWidth: CGFloat {
            sidebarMinWidth + summaryMinWidth + detailMinWidth
        }

        internal var rulesWindowIdealWidth: CGFloat {
            sidebarIdealWidth + summaryIdealWidth + detailIdealWidth
        }

        internal var settingsWindowMinWidth: CGFloat {
            sidebarMinWidth + detailMinWidth
        }

        internal var settingsWindowIdealWidth: CGFloat {
            sidebarIdealWidth + detailIdealWidth
        }
    }

    internal static func layoutMetrics(
        configuration: AppConfiguration,
        selection: SettingsSidebarSelection?,
        availableBrowsers: [DetectedBrowser],
        availableWidth: CGFloat? = nil,
        isSidebarCollapsed: Bool = false
    ) -> LayoutMetrics {
        let navigationState = SettingsNavigationState(
            configuration: configuration,
            selection: selection
        )
        let textCollections = makeTextCollections(
            configuration: configuration,
            navigationState: navigationState,
            availableBrowsers: availableBrowsers
        )
        let widthClass = layoutWidthClass(
            availableWidth: availableWidth ?? 1320,
            isSidebarCollapsed: isSidebarCollapsed
        )
        let widths = layoutWidths(
            textCollections: textCollections,
            widthClass: widthClass,
            isSidebarCollapsed: isSidebarCollapsed
        )

        return LayoutMetrics(
            widthClass: widthClass,
            isSidebarCollapsed: isSidebarCollapsed,
            sidebarMinWidth: widths.sidebarMinWidth,
            sidebarIdealWidth: widths.sidebarIdealWidth,
            sidebarMaxWidth: widths.sidebarMaxWidth,
            summaryMinWidth: widths.summaryMinWidth,
            summaryIdealWidth: widths.summaryIdealWidth,
            summaryMaxWidth: widths.summaryMaxWidth,
            detailMinWidth: widths.detailMinWidth,
            detailIdealWidth: widths.detailIdealWidth,
            detailMaxWidth: widths.detailMaxWidth,
            contentPadding: widthClass == .compact ? 18 : 24,
            cardPadding: widthClass == .compact ? 16 : 20,
            usesStackedRuleHeader: widthClass == .compact,
            usesCompactDetailLayout: widthClass != .wide
        )
    }

    internal static func minimumResizableWindowWidth(
        configuration: AppConfiguration,
        selection: SettingsSidebarSelection?,
        availableBrowsers: [DetectedBrowser]
    ) -> CGFloat {
        let collapsedMetrics = layoutMetrics(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers,
            availableWidth: 880,
            isSidebarCollapsed: true
        )

        if usesSettingsDetailLayout(for: selection) {
            return max(620, collapsedMetrics.detailMinWidth + collapsedMetrics.contentPadding * 2)
        }

        return max(760, collapsedMetrics.summaryMinWidth + collapsedMetrics.detailMinWidth)
    }

    internal static func preferredInitialWindowWidth(
        configuration: AppConfiguration,
        selection: SettingsSidebarSelection?,
        availableBrowsers: [DetectedBrowser]
    ) -> CGFloat {
        let expandedMetrics = layoutMetrics(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers,
            availableWidth: 1280,
            isSidebarCollapsed: false
        )

        if usesSettingsDetailLayout(for: selection) {
            return max(980, expandedMetrics.settingsWindowIdealWidth)
        }

        return max(1120, expandedMetrics.rulesWindowIdealWidth)
    }

    private static func makeTextCollections(
        configuration: AppConfiguration,
        navigationState: SettingsNavigationState,
        availableBrowsers: [DetectedBrowser]
    ) -> LayoutTextCollections {
        let sidebarTexts = configuration.ruleGroups.map(\.name) + [
            "全部规则",
            "通用设置",
            "关于"
        ]
        let ruleTexts = navigationState.displayedRules.flatMap { rule in
            let viewModel = RuleCardViewModel(rule: rule)
            return [viewModel.title, viewModel.patternText, viewModel.targetText]
        }
        let detailTexts = availableBrowsers.flatMap { browser in
            [browser.name] + browser.profiles.map(\.displayName)
        } + configuration.ruleGroups.map(\.name) + ruleTexts + [
            navigationState.navigationTitle,
            navigationState.detailTitle,
            "当前浏览器不提供可选 Profile"
        ]

        return LayoutTextCollections(
            sidebarTexts: sidebarTexts,
            ruleTexts: ruleTexts,
            detailTexts: detailTexts
        )
    }

    private static func longestTextCount(in texts: [String]) -> Int {
        max(texts.map(\.count).max() ?? 0, 1)
    }

    private static func layoutWidths(
        textCollections: LayoutTextCollections,
        widthClass: LayoutWidthClass,
        isSidebarCollapsed: Bool
    ) -> ComputedColumnWidths {
        let sidebarIdealWidth = sidebarIdealWidth(
            textCollections: textCollections,
            widthClass: widthClass,
            isSidebarCollapsed: isSidebarCollapsed
        )
        let summaryMinWidth = summaryMinimumWidth(
            for: widthClass,
            isSidebarCollapsed: isSidebarCollapsed
        )
        let detailMinWidth = detailMinimumWidth(
            for: widthClass,
            isSidebarCollapsed: isSidebarCollapsed
        )
        let summaryIdealWidth = summaryIdealWidth(
            textCollections: textCollections,
            widthClass: widthClass,
            minimum: summaryMinWidth
        )
        let detailIdealWidth = detailIdealWidth(
            textCollections: textCollections,
            widthClass: widthClass,
            minimum: detailMinWidth
        )

        return ComputedColumnWidths(
            sidebarMinWidth: isSidebarCollapsed ? 0 : max(widthClass == .compact ? 168 : 180, sidebarIdealWidth - 20),
            sidebarIdealWidth: sidebarIdealWidth,
            sidebarMaxWidth: isSidebarCollapsed ? 0 : max(sidebarIdealWidth + 40, 240),
            summaryMinWidth: summaryMinWidth,
            summaryIdealWidth: summaryIdealWidth,
            summaryMaxWidth: max(summaryIdealWidth + 84, summaryIdealWidth),
            detailMinWidth: detailMinWidth,
            detailIdealWidth: detailIdealWidth,
            detailMaxWidth: max(detailIdealWidth + 84, detailIdealWidth)
        )
    }

    private static func sidebarIdealWidth(
        textCollections: LayoutTextCollections,
        widthClass: LayoutWidthClass,
        isSidebarCollapsed: Bool
    ) -> CGFloat {
        guard isSidebarCollapsed == false else {
            return 0
        }

        return clampedWidth(
            longestTextCount(in: textCollections.sidebarTexts),
            base: 92,
            characterWidth: 7,
            minimum: widthClass == .compact ? 180 : 196,
            maximum: 280
        )
    }

    private static func summaryIdealWidth(
        textCollections: LayoutTextCollections,
        widthClass: LayoutWidthClass,
        minimum: CGFloat
    ) -> CGFloat {
        clampedWidth(
            longestTextCount(in: textCollections.ruleTexts),
            base: widthClass == .wide ? 240 : widthClass == .regular ? 220 : 200,
            characterWidth: widthClass == .compact ? 6.5 : 7.5,
            minimum: minimum,
            maximum: widthClass == .wide ? 620 : widthClass == .regular ? 520 : 420
        )
    }

    private static func detailIdealWidth(
        textCollections: LayoutTextCollections,
        widthClass: LayoutWidthClass,
        minimum: CGFloat
    ) -> CGFloat {
        clampedWidth(
            longestTextCount(in: textCollections.detailTexts),
            base: widthClass == .wide ? 280 : widthClass == .regular ? 240 : 220,
            characterWidth: widthClass == .compact ? 5.5 : 6.2,
            minimum: minimum,
            maximum: widthClass == .wide ? 640 : widthClass == .regular ? 540 : 440
        )
    }

    private static func layoutWidthClass(
        availableWidth: CGFloat,
        isSidebarCollapsed: Bool
    ) -> LayoutWidthClass {
        let effectiveWidth = availableWidth + (isSidebarCollapsed ? 180 : 0)

        switch effectiveWidth {
        case ..<1040:
            return .compact
        case ..<1320:
            return .regular
        default:
            return .wide
        }
    }

    private static func summaryMinimumWidth(
        for widthClass: LayoutWidthClass,
        isSidebarCollapsed: Bool
    ) -> CGFloat {
        switch widthClass {
        case .wide:
            return isSidebarCollapsed ? 380 : 360
        case .regular:
            return isSidebarCollapsed ? 340 : 320
        case .compact:
            return isSidebarCollapsed ? 320 : 280
        }
    }

    private static func detailMinimumWidth(
        for widthClass: LayoutWidthClass,
        isSidebarCollapsed: Bool
    ) -> CGFloat {
        switch widthClass {
        case .wide:
            return isSidebarCollapsed ? 440 : 420
        case .regular:
            return isSidebarCollapsed ? 380 : 360
        case .compact:
            return isSidebarCollapsed ? 340 : 320
        }
    }

    private static func clampedWidth(
        _ textCount: Int,
        base: CGFloat,
        characterWidth: CGFloat,
        minimum: CGFloat,
        maximum: CGFloat
    ) -> CGFloat {
        min(maximum, max(minimum, base + CGFloat(textCount) * characterWidth))
    }
}
