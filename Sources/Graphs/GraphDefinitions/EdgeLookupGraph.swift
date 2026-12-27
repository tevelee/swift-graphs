/// A graph that can look up an edge by its endpoints.
///
/// The graph determines the lookup cost. An incidence graph can use the
/// default outgoing row scan or supply a faster index.
public protocol EdgeLookupGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// Returns the edge from source to destination, if it exists.
    ///
    /// - Parameters:
    ///   - source: The source vertex
    ///   - destination: The destination vertex
    /// - Returns: The edge descriptor if the edge exists, nil otherwise
    @inlinable
    func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor?
}

extension EdgeLookupGraph where Self: IncidenceGraph, VertexDescriptor: Equatable {
    /// Returns the first outgoing edge with the requested destination.
    /// - Complexity: One outgoing row lookup and at most one destination check per edge in that row.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        for edge in outgoingEdges(of: source) {
            if let vertex = self.destination(of: edge), vertex == destination { return edge }
        }
        return nil
    }

    // Only library views can inherit the cancellation policy. Keep the
    // default scan for client graphs free of a runtime conformance check.
    @inlinable
    func firstEdgeInView(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return nil }
        // A buffered row can keep yielding edges after a destination check cancels.
        for edge in cancellation.elements(outgoingEdges(of: source)) {
            if let vertex = self.destination(of: edge), !cancellation.hasRunOut, vertex == destination {
                return cancellation.hasRunOut ? nil : edge
            }
        }
        return nil
    }
}

extension IncidenceGraph where VertexDescriptor: Equatable {
    /// Returns every edge from source to destination, in the order of the outgoing row.
    /// Filtered and induced views skip the row when either endpoint is excluded.
    /// Within `withTaskCancellation`, an interrupted lookup discards any matches and returns an empty array.
    /// - Complexity: One outgoing row lookup and one destination check per edge in that row.
    @inlinable
    public func edges(from source: VertexDescriptor, to destination: VertexDescriptor) -> [EdgeDescriptor] {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut else { return [] }
        if let matches = filteredMatches(from: source, to: destination) { return matches }
        var matches: [EdgeDescriptor] = []
        forEachDestination(from: source, cancellation: cancellation) { edge, vertex in
            if vertex == destination { matches.append(edge) }
        }
        return cancellation.hasRunOut ? [] : matches
    }
}
