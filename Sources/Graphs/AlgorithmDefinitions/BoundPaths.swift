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

    /// Builds the reachable predecessor tree. Each vertex stores its distance and each edge stores its original descriptor.
    /// Returns nil for an incomplete or unrooted result, a negative cycle or an invalid predecessor chain.
    public func tree() -> KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>? where Base: VertexListGraph {
        guard isComplete, let source = paths.source, !paths.hasNegativeCycle else { return nil }
        var result = KeyedGraph<Base.VertexDescriptor, Weight, Base.EdgeDescriptor>()
        for vertex in graph.vertices() {
            if case .finite(let weight) = paths.distances[vertex] { result[vertex] = weight }
        }
        guard result.contains(vertex: source) else { return nil }
        for vertex in result.vertices() where vertex != source {
            guard let edge = paths.predecessors[vertex, default: nil], graph.destination(of: edge) == vertex,
                let parent = graph.source(of: edge), result.addEdge(from: parent, to: vertex, value: edge) != nil
            else { return nil }
        }
        guard result.reachableVertices(from: source).count == result.vertexCount else { return nil }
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
