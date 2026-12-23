#if canImport(Dispatch)
    import Dispatch
#endif

/// Computes independent rows on several cores and returns them in order.
///
/// `compute` runs on several threads at once. Callers only pass closures that read values nobody changes, and
/// strategies offer `multicore(limit:)` only when the client's types in those closures are `Sendable`.
@usableFromInline
final class CoreTeam<Workspace> {
    private let size: Int
    private let cancellation: GraphCancellation
    private let makeWorkspace: () -> Workspace
    private var idle: [Workspace] = []

    /// Creates a team without starting any work.
    ///
    /// - Parameters:
    ///   - size: The most cores to use at once.
    ///   - cancellation: Whether the caller's graph opted into task cancellation.
    ///   - makeWorkspace: Creates the storage that one core reuses for all of its rows.
    @usableFromInline
    init(size: Int, cancellation: GraphCancellation, makeWorkspace: @escaping () -> Workspace) {
        self.size = size
        self.cancellation = cancellation
        self.makeWorkspace = makeWorkspace
    }

    /// Returns one row per index, or nil if a row is missing or the task was cancelled.
    @usableFromInline
    func rows<Row>(for indices: Range<Int>, compute: @escaping (inout Workspace, Int) -> Row?) -> [Row]? {
        #if canImport(Dispatch)
            let shift = Shift(indices, idle: idle, makeWorkspace: makeWorkspace, compute: compute)
            idle = []
            // Dispatch runs as many of these at once as there are free cores. The rest find nothing left to do.
            // One of them runs on the calling thread. That thread belongs to the caller's task, so its search
            // notices a cancellation, and the other cores stop after the row they are working on.
            DispatchQueue.concurrentPerform(iterations: min(size, indices.count)) { _ in shift.work() }
            idle = shift.idle
            return shift.isStopped || cancellation.hasRunOut ? nil : shift.rows.compactMap { $0 }
        #else
            var workspace = idle.popLast() ?? makeWorkspace()
            var rows: [Row] = []
            rows.reserveCapacity(indices.count)
            for index in indices {
                guard !cancellation.hasRunOut, let row = compute(&workspace, index) else { return nil }
                rows.append(row)
            }
            idle.append(workspace)
            return cancellation.hasRunOut ? nil : rows
        #endif
    }
}

/// How many cores are worth starting for one search per vertex.
///
/// Starting a core takes about as long as 20,000 steps of a search. Smaller graphs finish sooner on fewer cores.
///
/// - Parameters:
///   - limit: The most cores the caller wants to use, or nil for every core.
///   - vertexCount: The number of searches, and the number of vertices that each one can reach.
///   - edgeCount: The number of edges that each search can follow.
/// - Returns: One or more. Dispatch never runs more at once than the machine has.
@usableFromInline
func coreCount(limit: Int?, vertexCount: Int, edgeCount: Int) -> Int {
    let steps = Double(vertexCount) * (Double(vertexCount) + Double(edgeCount))
    return max(1, min(limit ?? 256, Int(min(steps / 20_000, 256))))
}

extension Array {
    /// A copy with storage of its own, for one core.
    ///
    /// Cores that read the same storage also update the same reference count, and wait for each other to do so.
    @usableFromInline
    func separateCopy() -> [Element] {
        var copy: [Element] = []
        copy.reserveCapacity(count)
        copy.append(contentsOf: self)
        return copy
    }
}

#if canImport(Dispatch)
    /// The state that the cores share while they compute one range of rows. Only read or change a variable on `lock`.
    private final class Shift<Workspace, Row>: @unchecked Sendable {
        private let lock = DispatchQueue(label: "swift-graphs.core-team")
        private let start: Int
        private let makeWorkspace: () -> Workspace
        private let compute: (inout Workspace, Int) -> Row?
        private var remaining: Range<Int>
        private(set) var idle: [Workspace]
        private(set) var rows: [Row?]
        private(set) var isStopped = false

        init(
            _ indices: Range<Int>,
            idle: [Workspace],
            makeWorkspace: @escaping () -> Workspace,
            compute: @escaping (inout Workspace, Int) -> Row?
        ) {
            start = indices.lowerBound
            self.makeWorkspace = makeWorkspace
            self.compute = compute
            remaining = indices
            self.idle = idle
            rows = Array(repeating: nil, count: indices.count)
        }

        /// Computes rows on the current thread until none are left.
        func work() {
            guard var index = next() else { return }
            var workspace = lock.sync { idle.popLast() } ?? makeWorkspace()
            while true {
                guard let row = compute(&workspace, index) else {
                    lock.sync { isStopped = true }
                    return
                }
                guard let following = next(after: row, at: index) else { break }
                index = following
            }
            lock.sync { idle.append(workspace) }
        }

        private func next(after row: Row? = nil, at index: Int = 0) -> Int? {
            lock.sync {
                if let row { rows[index - start] = row }
                return isStopped ? nil : remaining.popFirst()
            }
        }
    }
#endif
