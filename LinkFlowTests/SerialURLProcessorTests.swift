import XCTest
@testable import LinkFlow

final class SerialURLProcessorTests: XCTestCase {
    func testRapidURLTasksRunInEnqueueOrder() {
        let processor = SerialURLProcessor(label: "com.linkflow.tests.serial-url-processor")
        let expectedValues = Array(0..<100)
        let group = DispatchGroup()
        let lock = NSLock()
        var processedValues: [Int] = []

        for value in expectedValues {
            group.enter()
            processor.enqueue {
                lock.lock()
                processedValues.append(value)
                lock.unlock()
                group.leave()
            }
        }

        let completed = group.wait(timeout: .now() + 2)

        XCTAssertEqual(completed, .success)
        XCTAssertEqual(processedValues, expectedValues)
    }
}
