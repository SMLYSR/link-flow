import AppKit

/// Apple Event 注册、URL 拦截入口
/// 遵循 AGENTS.md §二 系统集成层规范，注册 kInternetEventClass/kAEGetURL 事件
final class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - URL 事件串行队列

    /// URL 事件串行队列，保证顺序处理不丢失
    private let urlEventQueue = DispatchQueue(label: "com.linkflow.urlevent", qos: .userInitiated)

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

        // URL 事件入队，串行处理保证顺序
        urlEventQueue.async { [weak self] in
            self?.processURL(url)
        }
    }

    /// 处理单个 URL（已在串行队列中）
    /// - Parameter url: 待处理的 URL
    private func processURL(_ url: URL) {
        // TODO: 进入路由引擎 RouterEngine.route(url)
        print("[LinkFlow] URL intercepted: \(url.absoluteString)")
    }
}