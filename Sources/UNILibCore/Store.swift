import Foundation

@Observable
public final class Store<State: Equatable & Sendable, Action: Sendable> {
    /// Read and written only on `queue`.
    @ObservationIgnored private var value: State
    @ObservationIgnored let reducer: Reducer<State, Action>
    @ObservationIgnored private let queue = DispatchQueue(label: "store.queue", qos: .userInitiated)

    /// Waits for the actions already sent. Do not read it in a reducer.
    public var state: State {
        get {
            access(keyPath: \.state)
            return queue.sync { value }
        }
        set {
            queue.async { [weak self] in
                self?.update { $0 = newValue }
            }
        }
    }

    public init(initialState: State, reducer: Reducer<State, Action>) {
        self.value = initialState
        self.reducer = reducer
    }

    public func send(_ action: Action) {
        queue.async { [weak self] in
            guard let self else { return }
            self.update { self.reducer.reduce(&$0, action, self.send) }
        }
    }

    private func update(_ change: (inout State) -> Void) {
        let oldValue = value
        change(&value)
        guard oldValue != value else { return }
        // Only notifies. A write of the state here would undo the actions reduced in between.
        DispatchQueue.main.async {
            self.withMutation(keyPath: \.state) {}
        }
    }
}

extension Store: @unchecked Sendable {}
