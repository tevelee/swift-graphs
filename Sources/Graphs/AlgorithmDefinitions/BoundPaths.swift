import OrderedCollections

/// Saved paths paired with the original graph so callers can reconstruct routes without resupplying it.
public struct BoundPaths<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable> where Base.VertexDescriptor: Hashable {
    @usableFromInline let graph: Base
    @usableFromInline let paths: SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>

    /// Creates a result from a manually constructed row and its original graph.
    /// Graph queries already return this type. Keep shared topology and costs stable.
    @inlinable
    public init(graph: Base, paths: SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>) {
        self.graph = graph
        self.paths = paths
    }

    /// The saved data without the graph. Use this to retain just the labels and predecessors.
    @inlinable public var unbound: SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight> { paths }

    /// The recorded costs, including infinite labels for listed unreachable vertices.
    @inlinable public var distances: [Base.VertexDescriptor: Cost<Weight>] { paths.distances }

    /// The original predecessor edges, sharing storage with the saved row.
    @inlinable public var predecessors: [Base.VertexDescriptor: Base.EdgeDescriptor?] { paths.predecessors }

    /// Whether a reachable negative cycle invalidates the saved distances.
    @inlinable public var hasNegativeCycle: Bool { paths.hasNegativeCycle }

    /// The saved starting vertex, or nil if the result was constructed without a source.
    /// The source remains available after an interrupted search or a negative cycle.
    @inlinable
    public var source: Base.VertexDescriptor? { paths.source }

    /// The outcome of the saved search, including any reachable negative cycle.
    @inlinable
    public var status: ShortestPathStatus { paths.status }

    /// Whether the underlying search finished without interruption.
    /// Check `status == .complete` to also rule out a negative cycle.
    @inlinable
    public var isComplete: Bool { paths.isComplete }

    /// Looks up a saved distance without running another search.
    /// Returns nil if the bound graph checks task cancellation and the lookup is interrupted.
    @inlinable
    public func distance(to vertex: Base.VertexDescriptor) -> Cost<Weight>? {
        graph.indexedValue(paths.distance(to: vertex), or: nil)
    }

    /// Whether a valid finite distance was saved. An interrupted lookup returns false.
    /// On an incomplete row, the search may still have missed a reachable vertex.
    /// - Complexity: One distance lookup without following predecessor edges.
    @inlinable
    public func hasPath(to vertex: Base.VertexDescriptor) -> Bool {
        distance(to: vertex)?.finiteValue != nil
    }

    /// Reconstructs a path in the captured graph.
    @inlinable
    public func path(to vertex: Base.VertexDescriptor) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        paths.path(to: vertex, in: graph)
    }

    @inlinable
    var predecessorRoot: Base.VertexDescriptor? {
        guard status == .complete, let root = paths.source, !graph.hasRunOut,
            paths.predecessors[root, default: nil] == nil, !graph.hasRunOut
        else { return nil }
        return root
    }

    @inlinable
    func predecessor(
        of vertex: Base.VertexDescriptor,
        cancellation: GraphCancellation
    ) -> (parent: Base.VertexDescriptor, edge: Base.EdgeDescriptor)? {
        guard !cancellation.hasRunOut, let edge = paths.predecessors[vertex, default: nil],
            let parent = graph.predecessorSource(of: edge, endingAt: vertex, cancellation: cancellation)
        else { return nil }
        return (parent, edge)
    }

    // Each projection contains only distinct vertices with finite labels.
    // Comparing counts detects omitted leaves without a second vertex listing
    // or an extra set of descriptors. A sparse row can omit infinite labels.
    @inlinable
    func coversReachableVertices(_ count: Int) -> Bool {
        guard !graph.hasRunOut else { return false }
        if count == paths.distances.count { return true }
        var finite = 0
        for distance in paths.distances.values {
            guard !graph.hasRunOut else { return false }
            if case .finite = distance { finite += 1 }
        }
        return count == finite
    }

    // Both projections validate the same ordered set of finite labels.
    @inlinable
    func visitReachableVertices(_ visit: (Base.VertexDescriptor, Weight) -> Bool) -> Bool {
        let cancellation = GraphCancellation(Base.self)
        func scan(_ vertices: some Sequence<Base.VertexDescriptor>) -> Bool {
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return false }
                let distance = paths.distances[vertex]
                guard !cancellation.hasRunOut else { return false }
                if case .finite(let weight) = distance, !visit(vertex, weight) { return false }
                if cancellation.hasRunOut { return false }
            }
            return !cancellation.hasRunOut
        }
        if let listing = paths.listing { return scan(listing) }
        // The same graph may arrive through a generic incidence-only caller.
        // Recover its listing without buffering it or casting individual vertices.
        func scanListing<G: VertexListGraph>(_ source: G) -> Bool {
            guard let vertices = AnySequence(source.vertices()) as? AnySequence<Base.VertexDescriptor> else { return false }
            return scan(vertices)
        }
        guard let listed = graph as? any VertexListGraph else { return false }
        return scanListing(listed)
    }

    /// Builds the reachable predecessor tree. Each vertex stores its distance and each edge stores its original descriptor.
    /// Uses the saved vertex order or, if absent, the bound graph's vertex list.
    /// Returns nil without either order, for an incomplete or unrooted result, a negative cycle, an invalid
    /// predecessor chain or a listing that omits or repeats a reachable vertex.
    @inlinable
    public func makePredecessorGraph() -> KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>? {
        guard let source = predecessorRoot else { return nil }
        var result = KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>()
        let cancellation = GraphCancellation(Base.self)
        var listed = 0
        let complete = visitReachableVertices { vertex, weight in
            result[vertex] = weight
            listed += 1
            return true
        }
        guard complete, listed == result.vertexCount, coversReachableVertices(listed), result.contains(vertex: source) else { return nil }
        for vertex in result.vertices() {
            guard !cancellation.hasRunOut else { return nil }
            if vertex == source { continue }
            guard let (parent, edge) = predecessor(of: vertex, cancellation: cancellation),
                result.addEdge(from: parent, to: vertex, value: edge) != nil
            else { return nil }
        }
        // The new keyed graph does not inherit the original graph's cancellation policy.
        guard !cancellation.hasRunOut else { return nil }
        let count =
            cancellation.enabled
            ? CancellableGraphView(base: result).reachableVertices(from: source).count
            : result.reachableVertices(from: source).count
        guard !cancellation.hasRunOut, count == result.vertexCount else { return nil }
        return result
    }
}

extension BoundPaths: Sendable where Base: Sendable, Base.VertexDescriptor: Sendable, Base.EdgeDescriptor: Sendable, Weight: Sendable {}

extension BoundPaths {
    /// A closest finite match among the saved labels, with ties in any order.
    /// On an incomplete row, an unrecorded vertex may be closer. A negative cycle invalidates all labels.
    /// - Complexity: One scan of the saved labels, without reading the graph.
    @inlinable
    public func closestVertex(where matches: (Base.VertexDescriptor) -> Bool) -> Base.VertexDescriptor? {
        paths.closestMatch(where: matches, cancellation: GraphCancellation(Base.self))?.vertex
    }

    /// The least finite cost of reaching a matching vertex among the saved labels.
    /// Returns nil for a negative cycle or no finite match. An incomplete row may omit a cheaper match.
    /// - Complexity: One scan of the saved labels, without reading the graph.
    @inlinable
    public func shortestDistance(where matches: (Base.VertexDescriptor) -> Bool) -> Weight? {
        paths.closestMatch(where: matches, cancellation: GraphCancellation(Base.self))?.distance
    }

    /// Reconstructs a path to a closest finite match without repeating the search.
    @inlinable
    public func shortestPath(where matches: (Base.VertexDescriptor) -> Bool) -> GraphPath<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        paths.shortestPath(where: matches, in: graph)
    }
}

extension BoundPaths where Base.EdgeDescriptor: Equatable {
    /// Indexes the chosen route to each reachable vertex using the original edge descriptors.
    ///
    /// The root is the saved source. Children follow the saved vertex order or,
    /// if absent, the bound graph's vertex list. Depth counts
    /// edges, while `distance(to:)` on the saved result returns the actual route cost.
    /// The tree omits unreachable vertices. Use `makePredecessorGraph()` for a mutable keyed graph.
    ///
    /// - Returns: Nil without either order, for an interrupted search, a negative cycle, a missing source,
    ///   an invalid predecessor relation or a missing or repeated reachable vertex.
    /// - Complexity: O(V) expected time and O(R) space for R reachable vertices,
    ///   assuming constant-time endpoint and distance lookups.
    @inlinable
    public func tree() -> IndexedRootedTree<Base>? {
        guard let root = predecessorRoot else { return nil }
        var rows = TreeRows<Base.VertexDescriptor, Base.EdgeDescriptor>()
        let cancellation = GraphCancellation(Base.self)
        var found = false
        let complete = visitReachableVertices { vertex, _ in
            if vertex == root {
                guard !found else { return false }
                found = true
                return true
            }
            guard let (parent, edge) = predecessor(of: vertex, cancellation: cancellation) else { return false }
            rows.append(from: parent, to: vertex, via: edge)
            return true
        }
        guard complete, found, !cancellation.hasRunOut, let tree = IndexedRootedTree(base: graph, root: root, rows: rows),
            coversReachableVertices(tree.vertexCount)
        else { return nil }
        return tree
    }
}
