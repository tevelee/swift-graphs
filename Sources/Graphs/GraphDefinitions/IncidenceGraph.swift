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
    @usableFromInline typealias Neighbor = (inout Row.Iterator?) -> Vertex?
    @usableFromInline let row: Row?
    @usableFromInline let endpoints: Endpoints

    @inlinable
    init<G: Graph>(in graph: G, row: @autoclosure () -> Row, endpoint: @escaping (Row.Element) -> Vertex?) {
        self.init(row: row(), endpoints: Endpoints(in: G.self, endpoint: endpoint))
    }

    @inlinable
    init(row: @autoclosure () -> Row, endpoints: Endpoints) {
        self.row = endpoints.cancellation.hasRunOut ? nil : row()
        self.endpoints = endpoints
    }

    // A traversal can share the endpoint lookup across rows without retaining
    // any row or advancing an iterator before it is needed.
    @usableFromInline
    struct Endpoints {
        @usableFromInline let selected: Neighbor?
        @usableFromInline let endpoint: (Row.Element) -> Vertex?
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init<G: Graph>(in graph: G.Type, endpoint: @escaping (Row.Element) -> Vertex?) {
            self.cancellation = GraphCancellation(graph)
            self.selected = IncidenceVertices.selectedNeighbor(in: graph)
            self.endpoint = endpoint
        }

        @inlinable
        func vertices(in row: @autoclosure () -> Row) -> IncidenceVertices {
            IncidenceVertices(row: row(), endpoints: self)
        }
    }

    @inlinable
    func makeIterator() -> Iterator {
        Iterator(row: endpoints.cancellation.hasRunOut ? nil : row?.makeIterator(), endpoints: endpoints)
    }

    @usableFromInline
    struct Iterator: IteratorProtocol {
        @usableFromInline var row: Row.Iterator?
        @usableFromInline let endpoints: Endpoints

        @inlinable
        init(row: Row.Iterator?, endpoints: Endpoints) {
            self.row = row
            self.endpoints = endpoints
        }

        @inlinable
        mutating func next() -> Vertex? {
            let cancellation = endpoints.cancellation
            if let selected = endpoints.selected {
                if !cancellation.hasRunOut, let neighbor = selected(&row), !cancellation.hasRunOut { return neighbor }
                row = nil
                return nil
            }
            while !cancellation.hasRunOut, let edge = row?.next(), !cancellation.hasRunOut {
                if let vertex = endpoints.endpoint(edge), !cancellation.hasRunOut {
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
            guard !cancellation.hasRunOut, let other = destination(of: edge), !cancellation.hasRunOut else { return }
            visit(edge, other)
        }
    }

    /// Determines whether the specified vertex is a sink (has no outgoing edges).
    ///
    /// - Parameter vertex: The vertex to check
    /// - Returns: `true` if the vertex has no outgoing edges, `false` otherwise
    @inlinable
    public func isSink(_ vertex: VertexDescriptor) -> Bool {
        rowIsEmpty(outgoingEdges(of: vertex), degree: outDegree(of: vertex))
    }
}

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    /// Indexes the distinct neighbors of every vertex, including isolated vertices with no neighbors.
    /// Each edge joins its two endpoints in both directions. A loop adds the vertex itself once.
    /// Each distinct vertex is scanned once in listing order. Neighbors keep their first encounter order.
    /// For a single vertex of a bidirectional graph, use `weakNeighbors(of:)` to read only its incidences.
    ///
    /// - Complexity: O(V + E) expected time and space when enumerating outgoing edges is linear.
    @inlinable
    public func weakNeighborIndex() -> [VertexDescriptor: UniqueElements<VertexDescriptor>] {
        guard !hasRunOut else { return [:] }
        return weakNeighborIndex(over: vertexIndex().descriptors.elements).mapValues { UniqueElements($0) }
    }

    @inlinable
    func weakNeighborIndex(
        over vertices: some Sequence<VertexDescriptor>,
        recordingEdge: (VertexDescriptor, EdgeDescriptor) -> Void = { _, _ in }
    ) -> [VertexDescriptor: OrderedSet<VertexDescriptor>] {
        var neighbors: [VertexDescriptor: OrderedSet<VertexDescriptor>] = [:]
        let cancellation = GraphCancellation(Self.self)
        // Resolving a dictionary slot can cancel the task before the set
        // hashes its neighbor. Check between those two operations.
        func append(_ neighbor: VertexDescriptor, to row: inout OrderedSet<VertexDescriptor>) {
            if !cancellation.hasRunOut { row.append(neighbor) }
        }
        cancellation.forEach(vertices) { vertex in
            if neighbors[vertex] == nil, !cancellation.hasRunOut { neighbors[vertex] = [] }
            forEachDestination(from: vertex, cancellation: cancellation, recordingEdge: recordingEdge) { _, other in
                append(other, to: &neighbors[vertex, default: []])
                guard !cancellation.hasRunOut else { return }
                append(vertex, to: &neighbors[other, default: []])
            }
        }
        return cancellation.hasRunOut ? [:] : neighbors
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
