extension SearchAlgorithm {
    /// Creates a depth-first search algorithm with a specific order.
    ///
    /// - Parameter order: The DFS order to use for traversal.
    /// - Returns: A DFS ordered search algorithm instance.
    @inlinable
    public static func dfs<Graph>(order: DFSOrder<Graph>) -> Self where Self == DFSOrderedSearch<Graph> {
        .init(order: order)
    }
}

/// A lazy depth-first search that emits vertices in the requested order.
/// If a vertex reopens, only its first occurrence in that order is returned.
/// Observers still receive all discoveries and finishes.
public struct DFSOrderedSearch<Graph: IncidenceGraph>: SearchAlgorithm where Graph.VertexDescriptor: Hashable {
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// The DFS order to use for traversal.
    public let order: DFSOrder<Graph>
    @usableFromInline var base = DFSSearch<Graph>()

    /// Creates a new DFS ordered search algorithm.
    ///
    /// - Parameter order: The DFS order to use for traversal.
    @inlinable
    public init(order: DFSOrder<Graph>) {
        self.order = order
    }

    /// Adds a policy that decides whether candidate tree edges may be traversed.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (DepthFirstSearch<Graph>.TraversalCandidate) -> Bool) -> Self {
        var copy = self
        copy.base = base.allowingTraversal(predicate)
        return copy
    }

    /// Performs a depth-first search with specific ordering from the source vertex.
    ///
    /// - Parameters:
    ///   - source: The vertex to start search from.
    ///   - graph: The graph to search in.
    ///   - observation: An optional observation of the search progress.
    /// - Returns: A sequence of vertices in the specified order.
    @inlinable
    public func search(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> AnySequence<Graph.VertexDescriptor> {
        AnySequence {
            let buffer = SharedBuffer<Graph.VertexDescriptor>()
            var iterator = base.orderedIterator(from: source, in: graph, order: order, buffer: buffer, observation: observation)
            var emitted: Set<Graph.VertexDescriptor>? = base.reopeningDepth == nil ? nil : []
            return AnyIterator {
                while true {
                    while !buffer.elements.isEmpty {
                        let vertex = buffer.elements.removeFirst()
                        if emitted?.insert(vertex).inserted ?? true { return vertex }
                    }
                    guard iterator.advance() != nil else { return nil }
                }
            }
        }
    }
}

extension DFSOrderedSearch: AlgorithmObserving {}

extension DFSSearch {
    /// Ordered consumers collect vertices from events. Only candidate policies need visit snapshots.
    @inlinable
    func orderedIterator(
        from source: Graph.VertexDescriptor,
        in graph: Graph,
        order: DFSOrder<Graph>,
        buffer: SharedBuffer<Graph.VertexDescriptor>,
        observation: AlgorithmObservation<Event>?
    ) -> DepthFirstSearch<Graph>.Iterator {
        let events = order.makeObservation(graph, buffer).followed(by: observation)
        var iterator = search(from: source, in: graph, observation: events).makeIterator()
        iterator.recordsResults = shouldTraverse != nil
        return iterator
    }
}
