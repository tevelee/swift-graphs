/// A view of a bidirectional graph that treats it as undirected.
///
/// This view provides an undirected perspective of a bidirectional graph by
/// allowing each stored edge to be traversed in either direction. Parallel and reciprocal
/// stored edges remain distinct, and a loop contributes two incidences.
/// This is useful for algorithms that work on undirected graphs.
public struct UndirectedGraphView<
    Base: BidirectionalGraph
>: Graph
where
    Base.EdgeDescriptor: Hashable
{
    public typealias VertexDescriptor = Base.VertexDescriptor

    /// An edge descriptor in the undirected graph view.
    public struct EdgeDescriptor: Hashable {
        /// The underlying edge from the base graph.
        public let base: Base.EdgeDescriptor

        /// Whether this edge is flipped (represents the reverse direction).
        public let flipped: Bool

        /// Creates a new undirected edge descriptor.
        ///
        /// - Parameters:
        ///   - base: The underlying edge
        ///   - flipped: Whether this edge is flipped
        @inlinable
        public init(base: Base.EdgeDescriptor, flipped: Bool) {
            self.base = base
            self.flipped = flipped
        }
    }

    public let base: Base

    /// Creates a new undirected graph view.
    ///
    /// - Parameter base: The underlying bidirectional graph
    @inlinable
    public init(base: Base) {
        self.base = base
    }
}

extension UndirectedGraphView: Sendable where Base: Sendable {}
extension UndirectedGraphView.EdgeDescriptor: Sendable where Base.EdgeDescriptor: Sendable {}

extension UndirectedGraphView: VertexListGraph where Base: VertexListGraph {
    public typealias Vertices = Base.Vertices
    @inlinable
    public func vertices() -> Vertices { base.vertices() }

    @inlinable
    public var vertexCount: Int { base.vertexCount }
}

extension UndirectedGraphView: EdgeListGraph where Base: EdgeListGraph {
    public struct Edges: Sequence {
        @usableFromInline
        let baseEdges: Base.Edges

        @inlinable
        public init(baseEdges: Base.Edges) {
            self.baseEdges = baseEdges
        }

        @inlinable
        public func makeIterator() -> Iterator { Iterator(baseIterator: baseEdges.makeIterator()) }
        public struct Iterator: IteratorProtocol {
            @usableFromInline
            var baseIterator: Base.Edges.Iterator

            @inlinable
            public init(baseIterator: Base.Edges.Iterator) {
                self.baseIterator = baseIterator
            }

            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                baseIterator.next().map { EdgeDescriptor(base: $0, flipped: false) }
            }
        }
    }
    @inlinable
    public func edges() -> Edges { .init(baseEdges: base.edges()) }
    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

/// A stored representative has a second visible incidence that can be obtained in constant time.
protocol PairedEdgeList: EdgeListGraph & UndirectedIncidenceGraph {
    func opposite(of edge: EdgeDescriptor) -> EdgeDescriptor
}

extension UndirectedGraphView: PairedEdgeList where Base: EdgeListGraph {
    func opposite(of edge: EdgeDescriptor) -> EdgeDescriptor {
        .init(base: edge.base, flipped: !edge.flipped)
    }
}

extension UndirectedGraphView: IncidenceGraph {
    public struct OutgoingEdges: Sequence {
        @usableFromInline
        let base: Base
        @usableFromInline
        let vertex: Base.VertexDescriptor

        @usableFromInline
        let incoming: Bool

        @inlinable
        public init(base: Base, vertex: Base.VertexDescriptor) {
            self.init(base: base, vertex: vertex, incoming: false)
        }

        @inlinable
        init(base: Base, vertex: Base.VertexDescriptor, incoming: Bool) {
            self.base = base
            self.vertex = vertex
            self.incoming = incoming
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(outIt: base.outgoingEdges(of: vertex).makeIterator(), inIt: base.incomingEdges(of: vertex).makeIterator(), incoming: incoming)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline
            let incoming: Bool
            @usableFromInline
            var outIt: Base.OutgoingEdges.Iterator
            @usableFromInline
            var inIt: Base.IncomingEdges.Iterator

            @inlinable
            public init(base: Base, vertex: Base.VertexDescriptor, outIt: Base.OutgoingEdges.Iterator, inIt: Base.IncomingEdges.Iterator) {
                self.init(outIt: outIt, inIt: inIt, incoming: false)
            }

            @inlinable
            init(outIt: Base.OutgoingEdges.Iterator, inIt: Base.IncomingEdges.Iterator, incoming: Bool) {
                self.outIt = outIt
                self.inIt = inIt
                self.incoming = incoming
            }

            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                if let edge = outIt.next() { return EdgeDescriptor(base: edge, flipped: incoming) }
                if let edge = inIt.next() { return EdgeDescriptor(base: edge, flipped: !incoming) }
                return nil
            }
        }
    }

    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
        .init(base: base, vertex: vertex)
    }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? {
        edge.flipped ? base.destination(of: edge.base) : base.source(of: edge.base)
    }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? {
        edge.flipped ? base.source(of: edge.base) : base.destination(of: edge.base)
    }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int {
        base.outDegree(of: vertex) + base.inDegree(of: vertex)
    }
}

extension UndirectedGraphView: BidirectionalGraph {
    public typealias IncomingEdges = OutgoingEdges
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
        .init(base: base, vertex: vertex, incoming: true)
    }
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { outDegree(of: vertex) }
}

// MARK: - Convenience Methods for Creating UndirectedGraphView

extension BidirectionalGraph where EdgeDescriptor: Hashable {
    /// Returns an undirected view of this bidirectional graph.
    ///
    /// In the undirected view, each edge can be traversed in both directions,
    /// effectively treating the graph as undirected.
    /// - Returns: An `UndirectedGraphView` that represents the undirected graph
    @inlinable
    public func undirected() -> UndirectedGraphView<Self> {
        UndirectedGraphView(base: self)
    }
}

// MARK: - Chaining Support for UndirectedGraphView

extension UndirectedGraphView {
    /// Returns a directed view of this undirected graph.
    ///
    /// - Returns: The original bidirectional graph
    @inlinable
    public func directed() -> Base {
        base
    }
}

extension UndirectedGraphView: UndirectedIncidenceGraph {
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeDescriptor { edge.base }
}

extension Graph {
    /// Returns a predicate that accepts each underlying undirected edge once per run, or `nil` for a directed graph.
    @usableFromInline
    func unusedUndirectedEdgeFilter() -> ((EdgeDescriptor) -> Bool)? {
        // Open the existential without requiring parameterized existential runtime support.
        func filter<View: UndirectedIncidenceGraph>(_ view: View) -> ((EdgeDescriptor) -> Bool)? {
            var used: Set<View.EdgeIdentity> = []
            let accept: (View.EdgeDescriptor) -> Bool = { used.insert(view.edgeIdentity(of: $0)).inserted }
            return accept as? (EdgeDescriptor) -> Bool
        }
        return isUndirected ? (self as? any UndirectedIncidenceGraph).flatMap { filter($0) } : nil
    }
}

extension UndirectedGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension UndirectedGraphView: EdgePropertyGraph where Base: EdgePropertyGraph {
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge.base] }
}

extension UndirectedGraphView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension UndirectedGraphView {
    /// Adapts a base-graph cost for use on this view.
    /// Both orientations use the underlying edge and its original endpoints.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        .init { edge, view in cost.costToExplore(edge.base, view.base) }
    }
}

// Results retain descriptors without retaining the graph. Use the same key for the two
// incidences of a stored edge, while keeping their direction in paths and event payloads.
@usableFromInline
protocol OrientedEdgeDescriptor {
    var canonicalOrientation: Self { get }
}

extension UndirectedGraphView.EdgeDescriptor: OrientedEdgeDescriptor {
    @usableFromInline
    var canonicalOrientation: Self { Self(base: base, flipped: false) }
}

@usableFromInline
func edgeMembershipKey<Edge>(_ edge: Edge) -> Edge {
    (edge as? any OrientedEdgeDescriptor)?.canonicalOrientation as? Edge ?? edge
}
