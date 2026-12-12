extension VertexListGraph {
    /// Whether the graph stopped listing vertices because the current task was cancelled.
    ///
    /// Only a ``CancellableGraphView`` does that, also inside other views. An algorithm that works on a copy of the graph
    /// checks this between rounds and then returns what it has, which ``Graph/withTaskCancellation(_:)`` discards.
    /// On any other graph the algorithm finishes its work, so that nobody receives an incomplete result by surprise.
    @inlinable
    var hasRunOut: Bool {
        Task.isCancelled && !vertices().contains { _ in true }
    }
}
