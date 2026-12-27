import OrderedCollections

/// A directed copy of a finite graph's outgoing incidences, using its original vertex and edge descriptors.
///
/// Each outgoing incidence becomes an edge. A single undirected road therefore becomes two directed
/// edges and forms a directed cycle. Run undirected algorithms on the original view to retain the
/// shared identity of the two incidences.
/// Subsequent queries read only the snapshot. Properties stored separately on the base graph stay on the base.
public struct IncidenceSnapshot<Vertex: Hashable, Edge: Hashable>: IncidenceGraph, VertexListGraph, EdgeListGraph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = Edge

    @usableFromInline let outgoing: OrderedDictionary<Vertex, [Edge]>
    @usableFromInline let endpoints: [Edge: (source: Vertex, destination: Vertex)]
    public let edgeCount: Int

    @inlinable
    init<G: IncidenceGraph<Vertex, Edge>>(of graph: G, reachableFrom roots: some Sequence<Vertex>) {
        let cancellation = GraphCancellation(G.self)
        var outgoing: OrderedDictionary<Vertex, [Edge]> = [:]
        var endpoints: [Edge: (source: Vertex, destination: Vertex)] = [:]
        var edgeCount = 0

        for root in cancellation.elements(roots) { outgoing[root] = [] }
        // The ordered keys double as the queue of discovered vertices.
        var next = 0
        while next < outgoing.count, !cancellation.hasRunOut {
            let vertex = outgoing.keys[next]
            var edges: [Edge] = []
            graph.forEachDestination(from: vertex, cancellation: cancellation) { edge, destination in
                let discovered = outgoing.index(forKey: destination) != nil
                guard !cancellation.hasRunOut else { return }
                if !discovered {
                    outgoing[destination] = []
                    guard !cancellation.hasRunOut else { return }
                }
                edges.append(edge)
                endpoints[edge] = (vertex, destination)
            }
            guard !cancellation.hasRunOut else { break }
            // Appending discovered vertices preserves the current row's position.
            outgoing.values[next] = edges
            next += 1
            edgeCount += edges.count
        }
        if cancellation.hasRunOut {
            self.outgoing = [:]
            self.endpoints = [:]
            self.edgeCount = 0
            return
        }
        self.outgoing = outgoing
        self.endpoints = endpoints
        self.edgeCount = edgeCount
    }

    @inlinable public func vertices() -> UniqueElements<Vertex> { UniqueElements(outgoing.keys) }
    @inlinable public var vertexCount: Int { outgoing.count }
    @inlinable public func outgoingEdges(of vertex: Vertex) -> [Edge] { outgoing[vertex] ?? [] }
    @inlinable public func outDegree(of vertex: Vertex) -> Int { outgoing[vertex]?.count ?? 0 }
    @inlinable public func source(of edge: Edge) -> Vertex? { endpoints[edge]?.source }
    @inlinable public func destination(of edge: Edge) -> Vertex? { endpoints[edge]?.destination }

    /// Enumerates outgoing incidences in vertex order, including repeated edges.
    @inlinable public func edges() -> FlattenSequence<[[Edge]]> { outgoing.values.elements.joined() }
}

extension IncidenceSnapshot: AdjacencyGraph {
    /// Lists saved destinations in outgoing order, including repeated steps.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
        successors(of: vertex)
    }
}

/// Looks up an edge by scanning the edges that leave its source.
extension IncidenceSnapshot: EdgeLookupGraph {}

extension IncidenceSnapshot: Sendable where Vertex: Sendable, Edge: Sendable {}

extension IncidenceGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Captures the directed incidences reachable from the roots, including isolated roots.
    ///
    /// Reads each discovered vertex's outgoing sequence once in breadth-first order. Each
    /// sequence keeps its iteration order and multiplicity. Edges without a destination are skipped.
    /// Expected time and space are O(V + E) for the reachable vertices and incidences.
    @inlinable
    public func snapshot(reachableFrom roots: some Sequence<VertexDescriptor>) -> IncidenceSnapshot<VertexDescriptor, EdgeDescriptor> {
        IncidenceSnapshot(of: self, reachableFrom: roots)
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
    /// Captures every component in vertex iteration order, including isolated vertices.
    /// The snapshot records the two orientations of an undirected edge as separate directed edges.
    @inlinable
    public func snapshot() -> IncidenceSnapshot<VertexDescriptor, EdgeDescriptor> {
        guard !hasRunOut else { return snapshot(reachableFrom: EmptyCollection<VertexDescriptor>()) }
        return snapshot(reachableFrom: vertices())
    }
}
