import OrderedCollections

/// A connected property algorithm based on graph traversal.
public struct TraversalBasedConnectedPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph, Traversal: TraversalAlgorithm>
where Graph.VertexDescriptor: Hashable, Traversal.Graph == Graph {
    public typealias Event = Traversal.Event

    @usableFromInline
    let traversal: Traversal
    @usableFromInline
    let startingVertex: (Graph) -> Graph.VertexDescriptor?

    // Only the standard, unrestricted searches exhaust every visited row.
    @usableFromInline let exhaustsRows: Bool

    @inlinable
    init(unrestricted traversal: Traversal) {
        self.traversal = traversal
        startingVertex = { _ in nil }
        exhaustsRows = true
    }

    /// Creates a new traversal-based connected property algorithm.
    ///
    /// - Parameters:
    ///   - traversalAlgorithm: The traversal algorithm to use
    ///   - startingVertex: A function that selects the starting vertex for traversal
    @inlinable
    public init(
        using traversalAlgorithm: Traversal,
        startingVertex: @escaping (Graph) -> Graph.VertexDescriptor?
    ) {
        self.traversal = traversalAlgorithm
        self.startingVertex = startingVertex
        exhaustsRows = false
    }

    /// Requires every vertex to be reachable from this root along outgoing edges.
    public func startingAt(_ root: Graph.VertexDescriptor) -> Self {
        .init(using: traversal) { _ in root }
    }

    /// Checks if the graph is connected using traversal.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is connected, `false` otherwise
    @inlinable
    public func isConnected(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        guard !graph.hasRunOut else { return false }
        if let root = startingVertex(graph) {
            let count = graph.vertexCount
            guard !graph.hasRunOut else { return false }
            return areIncidentVerticesConnected(in: graph, from: root, count: count, observation: observation)
        }

        // A filtered view can count by consuming its only vertex listing.
        // Keep the first two vertices to recognize trivial graphs without opening any rows.
        let listing = graph.vertices()
        var roots = listing.makeIterator()
        guard let start = roots.next(), let second = roots.next() else { return !graph.hasRunOut }
        let reached = reachedVertices(in: graph, from: start, observation: observation)
        guard !graph.hasRunOut else { return false }
        if let randomAccess = listing as? any RandomAccessCollection, reached.count == randomAccess.count { return true }

        // Every edge out of a fully explored region stays inside it. Only the
        // other rows can join it to a new vertex. A custom traversal can leave
        // even its first row unexpanded, so include all rows in that case.
        let vertices = OrderedSet(JoinedSequences([start, second], IteratorSequence(roots)))
        guard !graph.hasRunOut else { return false }
        if reached.count == vertices.count { return true }
        guard !graph.isUndirected, let first = reached.first, let anchor = vertices.firstIndex(of: first) else { return false }
        let cancellation = GraphCancellation(Graph.self)
        var forest = DisjointSetForest(count: vertices.count)
        for (index, vertex) in vertices.enumerated() {
            guard !cancellation.hasRunOut else { return false }
            if reached.contains(vertex) {
                forest.join(index, anchor)
                if exhaustsRows { continue }
            }
            for edge in graph.outgoingEdges(of: vertex) {
                guard !cancellation.hasRunOut else { return false }
                guard let target = graph.destination(of: edge), let next = vertices.firstIndex(of: target) else { continue }
                forest.join(index, next)
            }
        }
        return !cancellation.hasRunOut && forest.numberOfComponents == 1
    }

    /// Traverses from the supplied start and checks how many distinct vertices were reachable.
    @inlinable
    public func areIncidentVerticesConnected(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        count: Int,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        guard count > 1 else { return true }
        return reachedVertices(in: graph, from: start, observation: observation).count == count
    }

    @inlinable
    func reachedVertices(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        observation: AlgorithmObservation<Event>?
    ) -> Set<Graph.VertexDescriptor> {
        Set(graph.traverse(from: start, using: traversal, observation: observation).vertices)
    }
}
