import Foundation
import AppKit

internal extension AppDelegate {
    func setRuleEnabled(_ ruleID: RoutingRule.ID, isEnabled: Bool) {
        guard let existingRule = currentConfiguration.rules.first(where: { $0.id == ruleID }),
              existingRule.isEnabled != isEnabled else {
            return
        }

        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                try ruleStore.update { configuration in
                    guard let index = configuration.rules.firstIndex(where: { $0.id == ruleID }) else {
                        return
                    }

                    configuration.rules[index].isEnabled = isEnabled
                }
            } catch {
                self.logger.error(
                    """
                    Failed to update rule state: \
                    ruleID=\(ruleID.uuidString, privacy: .public), \
                    enabled=\(isEnabled, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )
            }
        }
    }

    func setRuleOrder(_ reorderedRules: [RoutingRule]) {
        let currentOrderedRuleIDs = currentConfiguration.rules
            .sorted { $0.priority < $1.priority }
            .map(\.id)

        guard reorderedRules.map(\.id) != currentOrderedRuleIDs else {
            return
        }

        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                try ruleStore.update { configuration in
                    configuration.rules = reorderedRules
                }
            } catch {
                self.logger.error(
                    """
                    Failed to reorder rules: \
                    count=\(reorderedRules.count, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )
            }
        }
    }

    func saveRule(
        _ draft: RuleEditorDraft,
        completion: @escaping (Result<RuleEditorDraft.SaveResult, Error>) -> Void
    ) {
        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                let result = draft.applying(to: ruleStore.configuration)
                try ruleStore.save(result.configuration)

                DispatchQueue.main.async {
                    completion(.success(result))
                }
            } catch {
                self.logger.error(
                    """
                    Failed to save rule: \
                    ruleID=\(draft.ruleID?.uuidString ?? "new", privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )

                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func saveGroup(
        _ draft: RuleGroupEditorDraft,
        completion: @escaping (Result<RuleGroupEditorDraft.SaveResult, Error>) -> Void
    ) {
        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                let result = draft.applying(to: ruleStore.configuration)
                try ruleStore.save(result.configuration)

                DispatchQueue.main.async {
                    completion(.success(result))
                }
            } catch {
                self.logger.error(
                    """
                    Failed to save group: \
                    groupID=\(draft.groupID?.uuidString ?? "new", privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )

                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func deleteGroup(
        _ groupID: RuleGroup.ID,
        completion: @escaping (Result<RuleGroupEditorDraft.DeleteResult, Error>) -> Void
    ) {
        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                let draft = RuleGroupEditorDraft(
                    groupID: groupID,
                    name: "",
                    icon: "folder"
                )
                guard let result = draft.deleting(from: ruleStore.configuration) else {
                    return
                }

                try ruleStore.save(result.configuration)

                DispatchQueue.main.async {
                    completion(.success(result))
                }
            } catch {
                self.logger.error(
                    """
                    Failed to delete group: \
                    groupID=\(groupID.uuidString, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )

                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func saveGeneralSettings(
        _ draft: GeneralSettingsDraft,
        completion: @escaping (Result<AppConfiguration, Error>) -> Void
    ) {
        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                let updatedConfiguration = draft.applying(to: ruleStore.configuration)
                try ruleStore.save(updatedConfiguration)

                DispatchQueue.main.async {
                    completion(.success(updatedConfiguration))
                }
            } catch {
                self.logger.error(
                    """
                    Failed to save general settings: \
                    fallbackBrowserId=\(draft.fallbackBrowserId, privacy: .public), \
                    interceptionEnabled=\(draft.isInterceptionEnabled, privacy: .public), \
                    recentURLLimit=\(draft.recentURLLimit, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )

                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func refreshGeneralSettingsStatus() {
        refreshDefaultBrowserStatusForUI()
        refreshLaunchAtLoginStatusForUI()
    }

    func openDefaultBrowserGuide() {
        let guideURL = defaultBrowserResolution?.guideURL ?? DefaultBrowserManager.defaultGuideURL
        guard defaultBrowserGuidePrompter() else {
            logger.info("Default browser guide was cancelled before opening System Settings")
            return
        }

        defaultBrowserGuideOpener(guideURL)
        logger.info("Opened default browser guide: guideURL=\(guideURL.absoluteString, privacy: .public)")
    }

    func setLaunchAtLoginEnabled(
        _ isEnabled: Bool,
        completion: @escaping (Result<LaunchAtLoginManager.Resolution, Error>) -> Void
    ) {
        urlEventProcessor.enqueue { [weak self] in
            guard let self else {
                return
            }

            do {
                let resolution = try self.launchAtLoginManager.setEnabled(isEnabled)
                self.publishLaunchAtLoginResolution(resolution)

                DispatchQueue.main.async {
                    completion(.success(resolution))
                }
            } catch {
                self.logger.error(
                    """
                    Failed to update launch-at-login state: \
                    enabled=\(isEnabled, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )

                DispatchQueue.main.async {
                    completion(.failure(error))
                }
            }
        }
    }

    func openLaunchAtLoginSystemSettings() {
        launchAtLoginManager.openSystemSettingsLoginItems()
    }
}

private extension AppDelegate {
    func refreshDefaultBrowserStatusForUI() {
        let resolution = defaultBrowserManager.checkStatus()
        publishDefaultBrowserResolution(resolution)
    }

    func refreshLaunchAtLoginStatusForUI() {
        let resolution = launchAtLoginManager.checkStatus()
        publishLaunchAtLoginResolution(resolution)
    }
}
