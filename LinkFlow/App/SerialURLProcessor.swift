import Foundation

/// 串行处理 URL 事件，保证快速连续点击时按入队顺序执行。
internal final class SerialURLProcessor {
    private let queue: DispatchQueue

    internal init(
        label: String = "com.linkflow.app.url-events",
        qos: DispatchQoS = .userInitiated
    ) {
        self.queue = DispatchQueue(label: label, qos: qos)
    }

    internal func enqueue(_ operation: @escaping () -> Void) {
        queue.async(execute: operation)
    }
}
