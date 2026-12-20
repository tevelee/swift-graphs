import OrderedCollections

/// A protocol that defines the incidence structure of a graph.
///
/// An incidence graph provides access to the edges incident to each vertex and allows
/// traversal from vertices to their neighbors. This is one of the most fundamental
/// graph concepts, enabling most graph algorithms.
///
/// - Note: This protocol is inspired by the Boost Graph Library's incidence graph concept.
///   It provides the minimal interface needed for graph traversal and neighbor access.
public protocol IncidenceGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The type of sequence returned when querying outgoing edges.
    associatedtype OutgoingEdges: Sequence<EdgeDescriptor>

    /// Returns all outgoing edges from the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A sequence of edge descriptors representing outgoing edges
    func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges

    /// Returns the source vertex of the specified edge.
    ///
    /// - Parameter edge: The edge to query
    /// - Returns: The source vertex, or `nil` if the edge is invalid
    func source(of edge: EdgeDescriptor) -> VertexDescriptor?

    /// Returns the destination vertex of the specified edge.
    ///
    /// - Parameter edge: The edge to query
    /// - Returns: The destination vertex, or `nil` if the edge is invalid
    func destination(of edge: EdgeDescriptor) -> VertexDescriptor?

    /// Returns the number of outgoing edges from the specified vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: The out-degree of the vertex
    func outDegree(of vertex: VertexDescriptor) -> Int
}

extension IncidenceGraph where OutgoingEdges: Collection {
    /// Counts the outgoing incidences using the collection's `count`.
    /// - Complexity: The cost of obtaining the collection plus O(1) for
    ///   random-access collections or O(n) for other collections.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { outgoingEdges(of: vertex).count }
}

/// A stored row may still have elements when the current task is cancelled.
/// Make a fresh cursor for each iteration and resolve endpoints only on demand.
@usableFromInline
struct IncidenceVertices<Row: Sequence, Vertex>: Sequence {
    @usableFromInline let row: Row?
    @usableFromInline let endpoint: (Row.Element) -> Vertex?
    @usableFromInline let cancellation: GraphCancellation

    @inlinable
    init<G: Graph>(in graph: G, row: @autoclosure () -> Row, endpoint: @escaping (Row.Element) -> Vertex?) {
        self.cancellation = GraphCancellation(G.self)
        self.row = cancellation.hasRunOut ? nil : row()
        self.endpoint = endpoint
    }

    @inlinable
    func makeIterator() -> Iterator {
        Iterator(row: cancellation.hasRunOut ? nil : row?.makeIterator(), endpoint: endpoint, cancellation: cancellation)
    }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        @usableFromInline var row: Row.Iterator?
        @usableFromInline let endpoint: (Row.Element) -> Vertex?
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init(row: Row.Iterator?, endpoint: @escaping (Row.Element) -> Vertex?, cancellation: GraphCancellation) {
            self.row = row
            self.endpoint = endpoint
            self.cancellation = cancellation
        }

        @inlinable
        mutating func next() -> Vertex? {
            while !cancellation.hasRunOut, let edge = row?.next(), !cancellation.hasRunOut {
                if let vertex = endpoint(edge), !cancellation.hasRunOut {
                    return vertex
                }
            }
            // Cancellation is task-local. A later caller must still see an exhausted iterator.
            row = nil
            return nil
        }
    }
}

extension IncidenceGraph {
    /// Returns all successor vertices of the specified vertex.
    ///
    /// This is a convenience method that extracts the destination vertices from
    /// all outgoing edges of the given vertex.
    ///
    /// - Parameter vertex: The vertex to query
    /// - Returns: A lazy sequence of successor vertices
    @inlinable
    public func successors(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        IncidenceVertices(in: self, row: outgoingEdges(of: vertex), endpoint: destination)
    }

    /// Buffered rows can outlive cancellation, and resolving an endpoint
    /// can itself cancel the task. Only pass finished incidences to the index.
    @inlinable
    func forEachDestination(
        from vertex: VertexDescriptor,
        cancellation: GraphCancellation,
        recordingEdge: (VertexDescriptor, EdgeDescriptor) -> Void = { _, _ in },
        _ visit: (EdgeDescriptor, VertexDescriptor) -> Void
    ) {
        cancellation.forEach(outgoingEdges(of: vertex)) { edge in
            recordingEdge(vertex, edge)
            guard let other = destination(of: edge), !cancellation.hasRunOut else { return }
            visit(edge, other)
        }
    }

    /// Determines whether the specified vertex is a sink (has no outgoing edges).
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex has no outgoing edges, `false` otherwise
    @inlinable
    public func isSink(vertex: VertexDescriptor) -> Bool {
        outDegree(of: vertex) == 0
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Indexes the distinct neighbors of every vertex, including isolated vertices with no neighbors.
    /// Each edge joins its two endpoints in both directions. A loop adds the vertex itself once.
    /// Neighbor order follows first encounter while scanning each vertex's outgoing edges in vertex order.
    /// For a single vertex of a bidirectional graph, use `weakNeighbors(of:)` to read only its incidences.
    ///
    /// - Complexity: O(V + E) expected time and space when enumerating outgoing edges is linear.
    @inlinable
    public func weakNeighborIndex() -> [VertexDescriptor: OrderedSet<VertexDescriptor>] {
        guard !hasRunOut else { return [:] }
        return weakNeighborIndex(over: vertices())
    }

    @inlinable
    func weakNeighborIndex(
        over vertices: some Sequence<VertexDescriptor>,
        recordingEdge: (VertexDescriptor, EdgeDescriptor) -> Void = { _, _ in }
    ) -> [VertexDescriptor: OrderedSet<VertexDescriptor>] {
        var neighbors: [VertexDescriptor: OrderedSet<VertexDescriptor>] = [:]
        let cancellation = GraphCancellation(Self.self)
        cancellation.forEach(vertices) { vertex in
            if neighbors[vertex] == nil { neighbors[vertex] = [] }
            forEachDestination(from: vertex, cancellation: cancellation, recordingEdge: recordingEdge) { _, other in
                neighbors[vertex, default: []].append(other)
                neighbors[other, default: []].append(vertex)
            }
        }
        return cancellation.hasRunOut ? [:] : neighbors
    }

    /// Incoming incidences needed to visit both endpoints of a directed edge.
    /// Undirected graphs already supply both orientations through outgoingEdges.
    @inlinable
    func incomingIncidencesForWeakTraversal() -> [VertexDescriptor: [(edge: EdgeDescriptor, neighbor: VertexDescriptor)]] {
        guard !hasRunOut, !isUndirected else { return [:] }
        return incomingIncidencesForWeakTraversal(over: vertices())
    }

    @inlinable
    func incomingIncidencesForWeakTraversal(
        over vertices: some Sequence<VertexDescriptor>
    ) -> [VertexDescriptor: [(edge: EdgeDescriptor, neighbor: VertexDescriptor)]] {
        var incoming: [VertexDescriptor: [(edge: EdgeDescriptor, neighbor: VertexDescriptor)]] = [:]
        let cancellation = GraphCancellation(Self.self)
        cancellation.forEach(vertices) { vertex in
            forEachDestination(from: vertex, cancellation: cancellation) { edge, neighbor in
                guard neighbor != vertex else { return }
                incoming[neighbor, default: []].append((edge, vertex))
            }
        }
        return cancellation.hasRunOut ? [:] : incoming
    }

    /// Indexes incoming neighbors for algorithms that also accept outgoing-only graphs.
    @inlinable
    func predecessorIndex() -> [VertexDescriptor: [VertexDescriptor]] {
        var incoming: [VertexDescriptor: [VertexDescriptor]] = [:]
        let cancellation = GraphCancellation(Self.self)
        cancellation.forEach(vertices()) { vertex in
            forEachDestination(from: vertex, cancellation: cancellation) { _, neighbor in
                incoming[neighbor, default: []].append(vertex)
            }
        }
        return cancellation.hasRunOut ? [:] : incoming
    }
}
