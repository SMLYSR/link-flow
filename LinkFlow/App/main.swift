import AppKit

/// 应用入口 — 手动启动 NSApplication 并设置 AppDelegate
/// 遵循 ARCHITECTURE.md §1.1 生命周期规范：AppKit App Delegate
final class Application {
    static func main() {
        NSApplication.shared.setActivationPolicy(.accessory)
        NSApplication.shared.delegate = AppDelegate()
        NSApplication.shared.run()
    }
}

Application.main()