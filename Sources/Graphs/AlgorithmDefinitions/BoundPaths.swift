/// Saved paths paired with the original graph so callers can reconstruct routes without resupplying it.
public struct BoundPaths<Base: IncidenceGraph, Weight: AdditiveArithmetic & Comparable> where Base.VertexDescriptor: Hashable {
    fileprivate let graph: Base
    fileprivate let paths: SingleSourceShortestPaths<Base.VertexDescriptor, Base.EdgeDescriptor, Weight>

    /// Whether the underlying search finished without interruption.
    public var isComplete: Bool { paths.isComplete }

    /// Looks up a saved distance without running another search.
    public func distance(to vertex: Base.VertexDescriptor) -> Cost<Weight>? { paths.distance(to: vertex) }

    /// Reconstructs a path in the captured graph.
    public func path(to vertex: Base.VertexDescriptor) -> Path<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        paths.path(to: vertex, in: graph)
    }

    private var predecessorRoot: Base.VertexDescriptor? {
        guard isComplete, !paths.hasNegativeCycle, let root = paths.source,
            paths.predecessors[root, default: nil] == nil
        else { return nil }
        return root
    }

    private func predecessor(of vertex: Base.VertexDescriptor) -> (parent: Base.VertexDescriptor, edge: Base.EdgeDescriptor)? {
        guard let edge = paths.predecessors[vertex, default: nil], graph.destination(of: edge) == vertex,
            let parent = graph.source(of: edge)
        else { return nil }
        return (parent, edge)
    }

    /// Builds the reachable predecessor tree. Each vertex stores its distance and each edge stores its original descriptor.
    /// Returns nil for an incomplete or unrooted result, a negative cycle or an invalid predecessor chain.
    public func makePredecessorGraph() -> KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>? where Base: VertexListGraph {
        guard let source = predecessorRoot else { return nil }
        var result = KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>()
        for vertex in graph.vertices() {
            if case .finite(let weight) = paths.distances[vertex] { result[vertex] = weight }
        }
        guard !graph.hasRunOut, result.contains(vertex: source) else { return nil }
        for vertex in result.vertices() where vertex != source {
            guard !graph.hasRunOut, let (parent, edge) = predecessor(of: vertex),
                result.addEdge(from: parent, to: vertex, value: edge) != nil
            else { return nil }
        }
        guard !graph.hasRunOut, result.reachableVertices(from: source).count == result.vertexCount, !graph.hasRunOut else { return nil }
        return result
    }
}
extension SingleSourceShortestPaths {
    /// Binds the result to its original, unchanged graph. Shared storage must stay stable for the lifetime of the view.
    public func bound<G: IncidenceGraph<Vertex, Edge>>(to graph: G) -> BoundPaths<G, Weight> {
        .init(graph: graph, paths: self)
    }
}

extension BoundPaths {
    /// Reconstructs a path to a closest finite match without repeating the search.
    public func shortestPath(where matches: (Base.VertexDescriptor) -> Bool) -> Path<Base.VertexDescriptor, Base.EdgeDescriptor>? {
        paths.shortestPath(where: matches, in: graph)
    }
}

extension BoundPaths where Base: VertexListGraph, Base.EdgeDescriptor: Equatable {
    /// Indexes the chosen route to each reachable vertex using the original edge descriptors.
    ///
    /// The root is the saved source. Children follow the base vertex list. Depth counts
    /// edges, while `distance(to:)` on the saved result returns the actual route cost.
    /// The tree omits unreachable vertices. Use `makePredecessorGraph()` for a mutable keyed graph.
    ///
    /// - Returns: Nil for an interrupted search, a negative cycle, a missing source
    ///   or an invalid predecessor relation.
    /// - Complexity: O(V) expected time and O(R) space for R reachable vertices,
    ///   assuming constant-time endpoint and distance lookups.
    public func tree() -> IndexedRootedTree<Base>? {
        guard let root = predecessorRoot else { return nil }
        var rows = TreeRows<Base.VertexDescriptor, Base.EdgeDescriptor>()
        var found = false
        for vertex in graph.vertices() {
            guard !graph.hasRunOut else { return nil }
            guard case .finite = paths.distances[vertex] else { continue }
            if vertex == root {
                found = true
                continue
            }
            guard let (parent, edge) = predecessor(of: vertex) else { return nil }
            rows.append(from: parent, to: vertex, via: edge)
        }
        guard found else { return nil }
        return IndexedRootedTree(base: graph, root: root, rows: rows)
    }
}
