import OrderedCollections

/// A connected property algorithm based on graph traversal.
public struct TraversalBasedConnectedProperty<Graph: IncidenceGraph & VertexListGraph, Traversal: TraversalAlgorithm>
where Graph.VertexDescriptor: Hashable, Traversal.Graph == Graph {
    public typealias Event = Traversal.Event

    @usableFromInline
    let traversal: Traversal
    @usableFromInline
    var startingVertex: (Graph) -> Graph.VertexDescriptor?

    // Only the unrestricted BFS and DFS factories guarantee one visit per vertex and exhaust every visited row.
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
    @inlinable
    public func startingAt(_ root: Graph.VertexDescriptor) -> Self {
        var copy = self
        copy.startingVertex = { _ in root }
        return copy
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
        let selected = startingVertex(graph)
        guard !graph.hasRunOut else { return false }
        if let root = selected {
            let count = graph.vertexCount
            guard !graph.hasRunOut else { return false }
            // A configured traversal can stop before visiting even its root.
            // Keep the trivial case for unrestricted, unobserved searches.
            if count == 1, !exhaustsRows || observation != nil {
                let visited = visits(in: graph, from: root, observation: observation)
                return !graph.hasRunOut && visited.contains(root) && !graph.hasRunOut
            }
            return areIncidentVerticesConnected(in: graph, from: root, count: count, observation: observation)
        }
        return isWeaklyConnected(in: graph, observation: observation)
    }

    @inlinable
    func isWeaklyConnected(in graph: Graph, observation: AlgorithmObservation<Event>?) -> Bool {
        // A filtered view can retain its only listing while checking symmetry.
        // Only a traversal that exhausts each reached row can use symmetry to
        // rule out a link from an unvisited vertex.
        let symmetric = exhaustsRows && graph.isUndirected
        guard !graph.hasRunOut else { return false }

        // Keep the first two vertices to recognize trivial graphs without opening any rows.
        let listing = graph.vertices()
        var roots = listing.makeIterator()
        guard let start = roots.next(), let second = roots.next() else { return !graph.hasRunOut }
        let visited = visits(in: graph, from: start, observation: observation)
        guard !graph.hasRunOut else { return false }
        let count = (listing as? any RandomAccessCollection)?.count
        if exhaustsRows, visited.count == count { return !graph.hasRunOut }
        let reached = distinctVertices(visited)
        guard !graph.hasRunOut else { return false }
        if reached.count == count { return true }

        // Every edge out of a fully explored region stays inside it. Only the
        // other rows can join it to a new vertex. A custom traversal can leave
        // even its first row unexpanded, so include all rows in that case.
        let vertices = OrderedSet(JoinedSequences([start, second], IteratorSequence(roots)))
        guard !graph.hasRunOut else { return false }
        if reached.count == vertices.count { return true }
        // A zero budget can leave the reached set empty. In that case the
        // forest starts with every vertex separate and checks every row.
        guard !symmetric, let anchor = vertices.firstIndex(of: reached.first ?? start) else { return false }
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
        guard !graph.hasRunOut else { return false }
        guard count > 1 else { return true }
        let visited = visits(in: graph, from: start, observation: observation)
        let reached = exhaustsRows ? visited.count : distinctVertices(visited).count
        return !graph.hasRunOut && reached == count
    }

    @inlinable
    func visits(
        in graph: Graph,
        from start: Graph.VertexDescriptor,
        observation: AlgorithmObservation<Event>?
    ) -> [Graph.VertexDescriptor] {
        // Connectivity needs membership only. Use the same breadth-first row
        // order without building search snapshots or recording every edge.
        if exhaustsRows, observation == nil, Traversal.self == BreadthFirstSearch<Graph>.self {
            let distances = graph.shortestDistances(from: start)
            return graph.hasRunOut ? [] : Array(distances.keys)
        }
        return graph.traverse(from: start, using: traversal, observation: observation).vertices
    }

    @inlinable
    func distinctVertices(_ visited: [Graph.VertexDescriptor]) -> Set<Graph.VertexDescriptor> {
        let cancellation = GraphCancellation(Graph.self)
        guard cancellation.enabled else { return Set(visited) }
        guard !cancellation.hasRunOut else { return [] }
        var reached = Set<Graph.VertexDescriptor>(minimumCapacity: visited.count)
        for vertex in visited {
            guard !cancellation.hasRunOut else { return [] }
            reached.insert(vertex)
        }
        return reached
    }
}
