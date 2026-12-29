import XCTest
import UNILibCore

@MainActor
final class StoreTests: XCTestCase {
    func testQuickSendsAreAllKept() {
        for _ in 0..<100 {
            let store = Store<Int, Int>(initialState: 0, reducer: Reducer { state, action, _ in state += action })
            for _ in 0..<20 { store.send(1) }
            drainMainRunLoop()
            XCTAssertEqual(store.state, 20)
        }
    }

    func testAFollowUpActionKeepsBothChanges() {
        for _ in 0..<100 {
            let store = Store<[String], String>(initialState: [], reducer: Reducer { state, action, send in
                if action == "done" {
                    // Keeps the barrier busy while the main queue handles the first change.
                    Thread.sleep(forTimeInterval: 0.0003)
                }
                state.append(action)
                if action == "load" { send("done") }
            })
            store.send("load")
            drainMainRunLoop()
            XCTAssertEqual(store.state, ["load", "done"])
        }
    }

    func testObserversAreNotifiedOnTheMainThread() {
        let store = Store<Int, Int>(initialState: 0, reducer: Reducer { state, action, _ in state += action })
        let notified = expectation(description: "observer notified")
        withObservationTracking {
            _ = store.state
        } onChange: {
            XCTAssertTrue(Thread.isMainThread)
            notified.fulfill()
        }
        store.send(1)
        wait(for: [notified], timeout: 1)
    }

    func testSettingTheStateReplacesItInOrderWithActions() {
        let store = Store<Int, Int>(initialState: 0, reducer: Reducer { state, action, _ in state += action })
        let notified = expectation(description: "observer notified")
        store.send(1)
        drainMainRunLoop()
        withObservationTracking {
            _ = store.state
        } onChange: {
            notified.fulfill()
        }
        store.state = 10
        store.send(5)
        XCTAssertEqual(store.state, 15)
        wait(for: [notified], timeout: 1)
    }

    private func drainMainRunLoop() {
        RunLoop.main.run(until: Date().addingTimeInterval(0.005))
    }
}
