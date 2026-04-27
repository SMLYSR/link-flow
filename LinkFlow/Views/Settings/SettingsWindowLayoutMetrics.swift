import SwiftUI

extension SettingsWindow {
    private struct LayoutTextCollections {
        let sidebarTexts: [String]
        let ruleTexts: [String]
        let detailTexts: [String]
    }

    internal struct LayoutMetrics: Equatable {
        internal let sidebarMinWidth: CGFloat
        internal let sidebarIdealWidth: CGFloat
        internal let sidebarMaxWidth: CGFloat
        internal let summaryMinWidth: CGFloat
        internal let summaryIdealWidth: CGFloat
        internal let summaryMaxWidth: CGFloat
        internal let detailMinWidth: CGFloat
        internal let detailIdealWidth: CGFloat
        internal let detailMaxWidth: CGFloat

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
        availableBrowsers: [DetectedBrowser]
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

        let sidebarIdealWidth = clampedWidth(
            longestTextCount(in: textCollections.sidebarTexts),
            base: 108,
            characterWidth: 8,
            minimum: 220,
            maximum: 320
        )
        let summaryIdealWidth = clampedWidth(
            longestTextCount(in: textCollections.ruleTexts),
            base: 300,
            characterWidth: 9,
            minimum: 520,
            maximum: 820
        )
        let detailIdealWidth = clampedWidth(
            longestTextCount(in: textCollections.detailTexts),
            base: 260,
            characterWidth: 7,
            minimum: 620,
            maximum: 920
        )

        return LayoutMetrics(
            sidebarMinWidth: max(200, sidebarIdealWidth - 24),
            sidebarIdealWidth: sidebarIdealWidth,
            sidebarMaxWidth: max(sidebarIdealWidth + 48, 260),
            summaryMinWidth: max(500, summaryIdealWidth - 60),
            summaryIdealWidth: summaryIdealWidth,
            summaryMaxWidth: max(summaryIdealWidth + 120, 680),
            detailMinWidth: max(560, detailIdealWidth - 80),
            detailIdealWidth: detailIdealWidth,
            detailMaxWidth: max(detailIdealWidth + 120, 780)
        )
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
