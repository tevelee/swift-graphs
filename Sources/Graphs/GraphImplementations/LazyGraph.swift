import OrderedCollections

/// A lazy incidence graph that computes edges on demand.
///
/// Supply a sequence of edges or neighbors for each vertex. A lookup can
/// stop at the first match without consuming the whole sequence.
///
/// ```swift
/// let open = roads.filterEdges { $0.destination != "Closed" }
/// let routes = LazyIncidenceGraph(neighbors: open.successors)
/// ```
///
/// Each row or degree request calls the provider. Return a fresh sequence
/// for each request, or use `memoized()` to share a finite row across reads.
public struct LazyIncidenceGraph<Vertex, Edge: EdgeProtocol<Vertex>, Edges: Sequence<Edge>> {
    /// Returns the outgoing edges of a vertex.
    public let edgeProvider: (VertexDescriptor) -> Edges

    /// Creates a graph from a closure that returns the outgoing edges of a vertex.
    @inlinable
    public init(edges: @escaping (VertexDescriptor) -> Edges) {
        self.edgeProvider = edges
    }
}

extension LazyIncidenceGraph: Graph {
    public typealias VertexDescriptor = Vertex
    public typealias EdgeDescriptor = Edge
}

/// Looks up an edge by computing the edges that leave its source.
extension LazyIncidenceGraph: EdgeLookupGraph where Vertex: Equatable {}

/// Looks up an edge by computing the edges that leave its source.
extension LazyIncidenceGraph.WithVertices: EdgeLookupGraph where Vertex: Equatable {}

extension LazyIncidenceGraph: IncidenceGraph {
    @inlinable
    public func outgoingEdges(of vertex: Vertex) -> Edges {
        edgeProvider(vertex)
    }

    @inlinable
    public func source(of edge: Edge) -> Vertex? {
        edge.source
    }

    @inlinable
    public func destination(of edge: Edge) -> Vertex? {
        edge.destination
    }

    /// Counts the outgoing edges. A collection supplies its own count.
    /// Counting any other sequence consumes the row and requires it to end.
    @inlinable
    public func outDegree(of vertex: Vertex) -> Int {
        let edges = edgeProvider(vertex)
        if let collection = edges as? any Collection { return collection.count }
        return edges.reduce(0) { count, _ in count + 1 }
    }
}

extension LazyIncidenceGraph {
    /// Returns a view that enumerates the supplied vertices and computes outgoing edges on demand.
    ///
    /// Supply every vertex exactly once, including isolated vertices and both endpoints of
    /// every edge. The collection defines the iteration order. Creating the view and listing
    /// or counting its vertices never calls the edge provider.
    ///
    /// This view forwards every outgoing edge. To keep only edges between
    /// selected vertices, use `induced(by:)` with hashable vertices.
    @inlinable
    public func withVertices<Vertices: Collection<Vertex>>(_ vertices: Vertices) -> WithVertices<Vertices> {
        WithVertices(base: self, vertices: vertices)
    }

    /// A lazy incidence graph with a caller-supplied collection of all its vertices.
    public struct WithVertices<Vertices: Collection<Vertex>>: IncidenceGraph, VertexListGraph {
        public typealias VertexDescriptor = Vertex
        public typealias EdgeDescriptor = Edge

        /// The graph that provides outgoing edges.
        public let base: LazyIncidenceGraph

        @usableFromInline
        let vertexList: Vertices

        @usableFromInline
        init(base: LazyIncidenceGraph, vertices: Vertices) {
            self.base = base
            self.vertexList = vertices
        }

        /// Returns the supplied collection in its original order.
        @inlinable
        public func vertices() -> Vertices { vertexList }

        /// The number of vertices in the supplied collection.
        @inlinable
        public var vertexCount: Int { vertexList.count }

        /// Computes the outgoing edges of the given vertex.
        @inlinable
        public func outgoingEdges(of vertex: Vertex) -> Edges { base.outgoingEdges(of: vertex) }

        /// Returns the source of the given edge.
        @inlinable
        public func source(of edge: Edge) -> Vertex? { base.source(of: edge) }

        /// Returns the destination of the given edge.
        @inlinable
        public func destination(of edge: Edge) -> Vertex? { base.destination(of: edge) }

        /// Computes the number of outgoing edges of the given vertex.
        @inlinable
        public func outDegree(of vertex: Vertex) -> Int { base.outDegree(of: vertex) }
    }
}

extension LazyIncidenceGraph: AdjacencyGraph {
    /// Requests one row and reads its destinations on demand.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
        successors(of: vertex)
    }
}

extension LazyIncidenceGraph.WithVertices: AdjacencyGraph {
    /// Reads the underlying row without scanning the supplied vertices.
    @inlinable
    public func adjacentVertices(of vertex: Vertex) -> some Sequence<Vertex> {
        base.adjacentVertices(of: vertex)
    }
}

extension LazyIncidenceGraph {
    /// Creates a graph from a closure that returns the neighbors of a vertex.
    @inlinable
    public init<Neighbors: Sequence<Vertex>>(neighbors: @escaping (VertexDescriptor) -> Neighbors)
    where Edges == LazyMapSequence<Neighbors, SimpleEdge<Vertex>> {
        self.edgeProvider = { source in
            neighbors(source).lazy.map {
                SimpleEdge(source: source, destination: $0)
            }
        }
    }

    /// Copies all reachable vertices and edges using breadth-first traversal.
    ///
    /// The graph must be finite. Each reachable row is read once and buffered
    /// so the copy preserves edges after discovery consumes the sequence.
    @inlinable
    public func materialize(from source: Vertex) -> AdjacencyList where Vertex: Hashable {
        let buffered = LazyIncidenceGraph<Vertex, Edge, [Edge]>(edges: { Array(outgoingEdges(of: $0)) })
        return buffered.materialize(from: source, using: .bfs())
    }
}

extension LazyIncidenceGraph where Edges: Collection {
    /// Materializes the lazy graph into a concrete AdjacencyList.
    ///
    /// This function traverses the lazy graph starting from the given source vertex
    /// to discover all reachable vertices and edges, then creates a concrete
    /// AdjacencyList that implements VertexListGraph for use with algorithms
    /// like Floyd-Warshall that require vertex enumeration. The list holds each vertex the
    /// traversal visits and each outgoing edge between two of them, once, whichever edges the
    /// traversal itself reports. A custom traversal requires replayable rows.
    /// Discovery and copying share the first collection
    /// the provider returns for each vertex. These collections are retained during materialization.
    ///
    /// - Parameters:
    ///   - source: The starting vertex for traversal to discover the graph structure
    ///   - traversalAlgorithm: The traversal algorithm to use
    /// - Returns: An AdjacencyList containing all discovered vertices and edges
    @inlinable
    public func materialize(
        from source: Vertex,
        using traversalAlgorithm: some TraversalAlgorithm<Self>
    ) -> AdjacencyList where Vertex: Hashable, Edge: EdgeProtocol<Vertex> {
        // Preserve the traversal's graph type while sharing rows with the copy pass.
        var rows: [Vertex: Edges] = [:]
        let input = Self { vertex in
            if let row = rows[vertex] { return row }
            let row = outgoingEdges(of: vertex)
            rows[vertex] = row
            return row
        }
        let result = input.traverse(from: source, using: traversalAlgorithm)

        var graph = AdjacencyList()

        let uniqueVertices = OrderedSet(result.vertices)

        var vertexMapping: [Vertex: OrderedVertexStorage.Vertex] = [:]
        for vertex in uniqueVertices {
            vertexMapping[vertex] = graph.addVertex()
        }

        // Traversals differ in which edges they report, so take each outgoing edge between discovered vertices.
        for vertex in uniqueVertices {
            guard let mappedSource = vertexMapping[vertex] else { continue }
            for edge in input.outgoingEdges(of: vertex) {
                guard let destinationVertex = self.destination(of: edge), let mappedDestination = vertexMapping[destinationVertex]
                else { continue }
                graph.addEdge(from: mappedSource, to: mappedDestination)
            }
        }

        return graph
    }

    /// Materializes the reachable graph into an adjacency list using breadth-first traversal.
    ///
    /// The edge provider runs once for each reachable vertex.
    /// The new list assigns its own vertex and edge descriptors. Use `snapshot(reachableFrom:)`
    /// to keep the original descriptors when both descriptor types are hashable.
    ///
    /// - Parameter source: The starting vertex for traversal to discover the graph structure
    /// - Returns: An AdjacencyList containing all discovered vertices and edges
    @inlinable
    public func materialize(from source: Vertex) -> AdjacencyList where Vertex: Hashable, Edge: EdgeProtocol<Vertex> {
        return materialize(from: source, using: .bfs())
    }
}
