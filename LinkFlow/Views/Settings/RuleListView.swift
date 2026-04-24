import SwiftUI

internal struct RuleListView: View {
    internal let allRules: [RoutingRule]
    internal let displayedRules: [RoutingRule]
    internal let selectedRuleID: RoutingRule.ID?
    internal let onToggleRuleEnabled: (RoutingRule.ID, Bool) -> Void
    internal let onSelectRule: (RoutingRule.ID) -> Void
    internal let onReorderRules: ([RoutingRule]) -> Void

    internal var body: some View {
        List {
            ForEach(displayedRules) { rule in
                Button {
                    onSelectRule(rule.id)
                } label: {
                    RuleCardView(
                        rule: rule,
                        isSelected: rule.id == selectedRuleID,
                        showsDragHandle: displayedRules.count > 1
                    ) { isEnabled in
                        onToggleRuleEnabled(rule.id, isEnabled)
                    }
                }
                .buttonStyle(.plain)
                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
            }
            .onMove(perform: moveRules)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color.clear)
    }
}

private extension RuleListView {
    func moveRules(fromOffsets: IndexSet, toOffset: Int) {
        let reorderedRules = RuleListReorderer.reorderedRules(
            allRules: allRules,
            displayedRules: displayedRules,
            fromOffsets: fromOffsets,
            toOffset: toOffset
        )
        onReorderRules(reorderedRules)
    }
}

internal enum RuleListReorderer {
    internal static func reorderedRules(
        allRules: [RoutingRule],
        displayedRules: [RoutingRule],
        fromOffsets: IndexSet,
        toOffset: Int
    ) -> [RoutingRule] {
        let orderedAllRules = allRules.sorted { lhs, rhs in
            if lhs.priority == rhs.priority {
                return lhs.name.localizedCompare(rhs.name) == .orderedAscending
            }

            return lhs.priority < rhs.priority
        }

        var reorderedDisplayedRules = displayedRules
        moveDisplayedRules(
            &reorderedDisplayedRules,
            fromOffsets: fromOffsets,
            toOffset: toOffset
        )

        let displayedRuleIDs = Set(displayedRules.map(\.id))
        var displayedIterator = reorderedDisplayedRules.makeIterator()

        let mergedRules = orderedAllRules.compactMap { rule -> RoutingRule? in
            guard displayedRuleIDs.contains(rule.id) else {
                return rule
            }

            return displayedIterator.next()
        }

        return mergedRules.enumerated().map { index, rule in
            var updatedRule = rule
            updatedRule.priority = index + 1
            return updatedRule
        }
    }

    private static func moveDisplayedRules(
        _ rules: inout [RoutingRule],
        fromOffsets: IndexSet,
        toOffset: Int
    ) {
        let movingRules = fromOffsets.map { rules[$0] }
        let remainingRules = rules.enumerated().compactMap { index, rule in
            fromOffsets.contains(index) ? nil : rule
        }

        let insertionIndex = min(max(toOffset, 0), remainingRules.count)
        rules = remainingRules
        rules.insert(contentsOf: movingRules, at: insertionIndex)
    }
}
