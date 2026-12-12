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
