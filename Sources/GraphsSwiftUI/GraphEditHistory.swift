#if canImport(SwiftUI)
    /// A bounded undo history for a diagram's caller-owned value state.
    ///
    /// Store this in SwiftUI state. Bind a diagram to `$history.value.offsets`
    /// and edit connections through `history.value` to undo both in order.
    /// Use a value type so saved states remain independent of subsequent edits.
    public struct GraphEditHistory<State: Equatable> {
        private var current: State
        private var previous: [State] = []
        private var next: [State] = []
        private let limit: Int

        /// Starts with the given state and stores up to `limit` undo steps.
        public init(_ value: State, limit: Int = 100) {
            precondition(limit > 0, "A history needs at least one undo step.")
            current = value
            self.limit = limit
        }

        /// Replacing the current state records one edit. An equal value leaves
        /// history unchanged, including any pending redo steps.
        public var value: State {
            get { current }
            set {
                guard newValue != current else { return }
                if previous.count == limit { previous.removeFirst() }
                previous.append(current)
                current = newValue
                next.removeAll(keepingCapacity: true)
            }
        }

        /// Whether there is an edit to undo.
        public var canUndo: Bool { !previous.isEmpty }
        /// Whether there is an edit to redo.
        public var canRedo: Bool { !next.isEmpty }

        /// Groups related mutations into one undo step.
        public mutating func edit(_ update: (inout State) -> Void) {
            update(&value)
        }

        /// Restores the preceding value if one is available.
        public mutating func undo() {
            guard let state = previous.popLast() else { return }
            next.append(current)
            current = state
        }

        /// Reapplies the last undone edit if the history has not branched.
        public mutating func redo() {
            guard let state = next.popLast() else { return }
            previous.append(current)
            current = state
        }
    }

    extension GraphEditHistory: Sendable where State: Sendable {}
#endif
