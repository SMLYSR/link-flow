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

    func testRapidURLTasksDoNotOverlapOrDropWorkUnderLoad() {
        let processor = SerialURLProcessor(label: "com.linkflow.tests.serial-url-processor-load")
        let expectedValues = Array(0..<100)
        let group = DispatchGroup()
        let lock = NSLock()
        var processedValues: [Int] = []
        var activeTaskCount = 0
        var maximumConcurrentTaskCount = 0

        for value in expectedValues {
            group.enter()
            processor.enqueue {
                lock.lock()
                activeTaskCount += 1
                maximumConcurrentTaskCount = max(
                    maximumConcurrentTaskCount,
                    activeTaskCount
                )
                lock.unlock()

                usleep(1_000)

                lock.lock()
                processedValues.append(value)
                activeTaskCount -= 1
                lock.unlock()
                group.leave()
            }
        }

        let completed = group.wait(timeout: .now() + 5)

        XCTAssertEqual(completed, .success)
        XCTAssertEqual(processedValues.count, expectedValues.count)
        XCTAssertEqual(processedValues, expectedValues)
        XCTAssertEqual(maximumConcurrentTaskCount, 1)
    }
}
