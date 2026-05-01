import AppKit

/// Apple Event 注册、URL 拦截入口
/// 遵循 AGENTS.md §二 系统集成层规范，注册 kInternetEventClass/kAEGetURL 事件
final class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - NSApplicationDelegate

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerAppleEventHandler()
    }

    // MARK: - Apple Event 注册

    /// 注册 Apple Events 处理函数，拦截系统分发的 http/https URL 点击事件
    private func registerAppleEventHandler() {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    /// 处理系统分发的 URL 事件
    /// - Parameters:
    ///   - event: Apple Event 描述符，包含 URL 字符串
    ///   - replyEvent: 回复事件（可选）
    @objc private func handleGetURL(event: NSAppleEventDescriptor, replyEvent: NSAppleEventDescriptor) {
        guard let urlString = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
              let url = URL(string: urlString) else {
            return
        }
        // TODO: 进入路由引擎 RouterEngine.route(url)
    }
}