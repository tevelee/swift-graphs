/// Views carry this marker through composition, including graphs without a vertex list.
/// Checking graph elements for exhaustion would invoke client code or read a lazy graph twice.
@usableFromInline
protocol TaskCancellableGraph {}

extension CancellableGraphView: TaskCancellableGraph {}
extension BipartiteGraphView: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension ComplementGraphView: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension ComputedEdgePropertyGraph: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension ComputedVertexPropertyGraph: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension FilteredGraphView: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension MemoizedGraph: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension ReversedGraphView: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension UndirectedGraphView: TaskCancellableGraph where Base: TaskCancellableGraph {}

extension Graph {
    /// Algorithms working on copied data may stop only when the caller opted into cancellation.
    @inlinable
    var hasRunOut: Bool {
        Task.isCancelled && Self.self is any TaskCancellableGraph.Type
    }
}

/// Resolve the graph's opt-in once for an iterator that polls in its inner loop.
/// The current task can change between calls to next(), so only cache the opt-in.
@usableFromInline
struct GraphCancellation: Sendable {
    @usableFromInline let enabled: Bool

    @inlinable init<G: Graph>(_ type: G.Type) {
        enabled = type is any TaskCancellableGraph.Type
    }

    @inlinable var hasRunOut: Bool { enabled && Task.isCancelled }
}
