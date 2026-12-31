/// A view of a bidirectional graph that treats it as undirected.
///
/// This view provides an undirected perspective of a bidirectional graph by
/// allowing each stored edge to be traversed in either direction. Each occurrence
/// contributes two incidences, including loops and equal parallel edges.
/// Applying this view again to its paired incidences preserves the original
/// edges. If a filter splits a pair, every visible direction becomes a separate
/// edge. Checking a filtered view for split pairs can scan the graph once at
/// construction. Keep its topology and captured predicates stable during use.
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

        // Both directions of an edge usually go into one table, so they need different hashes.
        @inlinable
        public func _rawHashValue(seed: Int) -> Int { base._rawHashValue(seed: flipped ? ~seed : seed) }
    }

    /// The graph whose edges are followed both ways.
    public let base: Base
    @usableFromInline let paired: Bool
    @usableFromInline let cancellation: GraphCancellation

    /// Creates a new undirected graph view.
    ///
    /// - Parameter base: The underlying bidirectional graph
    @inlinable
    public init(base: Base) {
        self.base = base
        self.paired = Self.usesExistingPairs(base)
        cancellation = GraphCancellation(Base.self)
    }
}

// These graphs store directed edges. Specializations over them can omit
// both the dynamic orientation check and the per-incidence conversion.
@usableFromInline
protocol DirectedEdgeStorage {}

extension KeyedGraph: DirectedEdgeStorage {}
extension StorageBackedAdjacencyList: DirectedEdgeStorage {}
extension AdjacencyMatrix: DirectedEdgeStorage {}

// A second undirected view can use the original pair when a view such as
// reversal or memoization preserves both orientations of the descriptor.
@usableFromInline
protocol OrientedIncidence {
    var flipped: Bool { get }
    var forward: Self { get }
    var opposite: Self { get }
}

extension UndirectedGraphView.EdgeDescriptor: OrientedIncidence {
    @inlinable var opposite: Self { Self(base: base, flipped: !flipped) }
    @inlinable var forward: Self { Self(base: base, flipped: false) }
}

extension UndirectedGraphView {
    @inlinable static var directedStorage: Bool { Base.self is any DirectedEdgeStorage.Type }

    @inlinable
    static func usesExistingPairs(_ graph: Base) -> Bool {
        !directedStorage && Base.EdgeDescriptor.self is any OrientedIncidence.Type && graph.isUndirected
    }

    @inlinable
    static func incidence(_ edge: Base.EdgeDescriptor, flipped: Bool, paired: Bool) -> EdgeDescriptor {
        if !directedStorage, paired, let oriented = edge as? any OrientedIncidence, oriented.flipped,
            let forward = oriented.forward as? Base.EdgeDescriptor
        {
            return EdgeDescriptor(base: forward, flipped: !flipped)
        }
        return EdgeDescriptor(base: edge, flipped: flipped)
    }
}

extension UndirectedGraphView: Sendable where Base: Sendable {}
extension UndirectedGraphView.EdgeDescriptor: Sendable where Base.EdgeDescriptor: Sendable {}

// A listing stores only the base sequence and a pairing flag. A row also
// keeps the graph and vertex to open its second half on demand.
extension UndirectedGraphView.Edges: Sendable where Base.Edges: Sendable {}
extension UndirectedGraphView.Edges.Iterator: Sendable where Base.Edges.Iterator: Sendable {}
extension UndirectedGraphView.OutgoingEdges: Sendable where Base: Sendable, Base.VertexDescriptor: Sendable {}
extension UndirectedGraphView.OutgoingEdges.Iterator: Sendable
where Base: Sendable, Base.VertexDescriptor: Sendable, Base.OutgoingEdges.Iterator: Sendable, Base.IncomingEdges.Iterator: Sendable {}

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
        @usableFromInline var paired = false

        /// Wraps each supplied descriptor as a forward edge, preserving its base value.
        /// A sequence alone cannot distinguish a paired reverse incidence from a
        /// one-way edge. Use `view.edges()` for descriptors that match the view's rows.
        @inlinable
        init(baseEdges: Base.Edges) {
            self.baseEdges = baseEdges
        }

        @inlinable
        public func makeIterator() -> Iterator {
            var iterator = Iterator(baseIterator: baseEdges.makeIterator())
            iterator.paired = paired
            return iterator
        }
        // Invert the iterator's normalization. Only a paired base can turn
        // a listed reverse incidence into a flipped outer descriptor.
        @inlinable
        public func _customContainsEquatableElement(_ edge: EdgeDescriptor) -> Bool? {
            let cancellation = GraphCancellation(Base.self)
            guard !cancellation.hasRunOut else { return false }
            let candidate: Base.EdgeDescriptor
            if paired, let oriented = edge.base as? any OrientedIncidence {
                guard !oriented.flipped else { return false }
                if edge.flipped {
                    guard let reverse = oriented.opposite as? Base.EdgeDescriptor else { return nil }
                    candidate = reverse
                } else {
                    candidate = edge.base
                }
            } else {
                guard !edge.flipped else { return false }
                candidate = edge.base
            }
            guard let found = baseEdges._customContainsEquatableElement(candidate) else { return nil }
            return found && !cancellation.hasRunOut
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline
            var baseIterator: Base.Edges.Iterator
            @usableFromInline var paired = false

            /// Wraps the remaining descriptors as forward edges without inferring pairs.
            /// Use `view.edges().makeIterator()` to apply the view's pairing rules.
            @inlinable
            init(baseIterator: Base.Edges.Iterator) {
                self.baseIterator = baseIterator
            }

            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                baseIterator.next().map { UndirectedGraphView.incidence($0, flipped: false, paired: paired) }
            }
        }
    }
    @inlinable
    public func edges() -> Edges {
        var edges = Edges(baseEdges: base.edges())
        edges.paired = paired
        return edges
    }
    @inlinable
    public var edgeCount: Int { base.edgeCount }
}

/// A stored representative has a second visible incidence that can be obtained in constant time.
protocol PairedEdgeList: EdgeListGraph & UndirectedIncidenceGraph {
    func opposite(of edge: EdgeDescriptor) -> EdgeDescriptor
}

extension UndirectedGraphView: PairedEdgeList where Base: EdgeListGraph {
    func opposite(of edge: EdgeDescriptor) -> EdgeDescriptor {
        edge.opposite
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
        @usableFromInline let paired: Bool
        @usableFromInline let cancellation: GraphCancellation

        @inlinable
        init(base: Base, vertex: Base.VertexDescriptor) {
            self.init(
                base: base,
                vertex: vertex,
                incoming: false,
                paired: UndirectedGraphView.usesExistingPairs(base),
                cancellation: GraphCancellation(Base.self)
            )
        }

        @inlinable
        init(base: Base, vertex: Base.VertexDescriptor, incoming: Bool, paired: Bool, cancellation: GraphCancellation) {
            self.cancellation = cancellation
            self.paired = paired
            self.base = base
            self.vertex = vertex
            self.incoming = incoming
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(self)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline
            let incoming: Bool
            @usableFromInline let paired: Bool
            @usableFromInline
            var outIt: Base.OutgoingEdges.Iterator?
            @usableFromInline
            var inIt: Base.IncomingEdges.Iterator?
            @usableFromInline
            var pending: OutgoingEdges?
            @usableFromInline let cancellation: GraphCancellation

            @inlinable
            init(_ edges: OutgoingEdges) {
                cancellation = edges.cancellation
                incoming = edges.incoming
                paired = !UndirectedGraphView.directedStorage && edges.paired
                // Opening the first half can cancel the task. Do not leave
                // the other half available when a different task resumes.
                guard let edgesToVisit = cancellation.checkedRead(edges.base.outgoingEdges(of: edges.vertex)),
                    let row = cancellation.checkedRead(edgesToVisit.makeIterator())
                else { return }
                outIt = row
                pending = paired ? nil : edges
            }

            @inlinable
            init(base: Base, vertex: Base.VertexDescriptor, outIt: Base.OutgoingEdges.Iterator, inIt: Base.IncomingEdges.Iterator) {
                cancellation = GraphCancellation(Base.self)
                self.outIt = outIt
                paired = UndirectedGraphView.usesExistingPairs(base)
                self.inIt = paired ? nil : inIt
                incoming = false
            }

            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                // Either half can be a buffered row that outlives the task.
                guard !cancellation.hasRunOut, let edge = advance(), !cancellation.hasRunOut else {
                    outIt = nil
                    pending = nil
                    inIt = nil
                    return nil
                }
                return edge
            }

            @inlinable
            mutating func advance() -> EdgeDescriptor? {
                if outIt != nil {
                    if let edge = outIt?.next() {
                        return UndirectedGraphView.incidence(edge, flipped: incoming, paired: paired)
                    }
                    outIt = nil
                    guard !cancellation.hasRunOut else { return nil }
                    if let pending {
                        guard let edgesToVisit = cancellation.checkedRead(pending.base.incomingEdges(of: pending.vertex)),
                            let row = cancellation.checkedRead(edgesToVisit.makeIterator())
                        else { return nil }
                        self.pending = nil
                        inIt = row
                    }
                }
                guard let edge = inIt?.next() else { return nil }
                return EdgeDescriptor(base: edge, flipped: !incoming)
            }
        }
    }

    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
        .init(base: base, vertex: vertex, incoming: false, paired: !Self.directedStorage && paired, cancellation: cancellation)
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
        cancellation.combinedCount(base.outDegree(of: vertex), paired ? 0 : base.inDegree(of: vertex), +)
    }
}

extension UndirectedGraphView: BidirectionalGraph {
    public typealias IncomingEdges = OutgoingEdges
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> IncomingEdges {
        .init(base: base, vertex: vertex, incoming: true, paired: !Self.directedStorage && paired, cancellation: cancellation)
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
    /// Returns the base descriptor for either orientation. Equal values in
    /// an inline graph share a key even when they occur several times.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeDescriptor { edge.base }
}

// A set suffices when the backing store gives every occurrence its own key.
// Custom edge stores can reuse descriptors, so opt in only known representations.
private protocol DistinctEdgeStorage {}
extension KeyedGraph: DistinctEdgeStorage {}
extension AdjacencyMatrix: DistinctEdgeStorage {}
extension StorageBackedAdjacencyList: DistinctEdgeStorage where EdgeStore == OrderedEdgeStorage<VertexStore.Vertex> {}

private protocol DistinctPairs {}
extension UndirectedGraphView: DistinctPairs where Base: DistinctEdgeStorage {}

/// Positive counts are unmatched forward incidences, negative counts are
/// unmatched reverse incidences. Equal descriptors can occur many times,
/// including in the same row for a loop.
struct IncidencePairs<Edge, Identity: Hashable> {
    private let flipped: ((Edge) -> Bool)?
    private var balances: [Identity: Int] = [:]

    init() {
        // Resolve orientation once per scan, outside the per-incidence loop.
        func orientation<T: OrientedIncidence>(_: T.Type) -> ((Edge) -> Bool)? {
            let read: (T) -> Bool = { $0.flipped }
            return read as? (Edge) -> Bool
        }
        if let type = Edge.self as? any OrientedIncidence.Type {
            flipped = orientation(type)
        } else {
            flipped = nil
        }
    }

    var complete: Bool { balances.values.allSatisfy { $0 == 0 } }

    /// Accept the first incidence of each occurrence, in either traversal direction.
    @discardableResult
    mutating func insert(_ edge: Edge, identity: Identity) -> Bool {
        Self.record(flipped?(edge), in: &balances[identity, default: 0])
    }

    private static func record(_ flipped: Bool?, in balance: inout Int) -> Bool {
        // Other UndirectedIncidenceGraph conformers supply one identity per pair.
        if flipped ?? (balance != 0) {
            balance -= 1
            return balance < 0
        }
        balance += 1
        return balance > 0
    }
}

extension Graph {
    /// Returns a predicate that accepts each undirected occurrence once per run.
    @usableFromInline
    func unusedUndirectedEdgeFilter() -> ((EdgeDescriptor) -> Bool)? {
        // Open the existential without requiring parameterized existential runtime support.
        func filter<View: UndirectedIncidenceGraph>(_ view: View) -> ((EdgeDescriptor) -> Bool)? {
            if view is any DistinctPairs {
                var used: Set<View.EdgeIdentity> = []
                let accept: (View.EdgeDescriptor) -> Bool = { used.insert(view.edgeIdentity(of: $0)).inserted }
                return accept as? (EdgeDescriptor) -> Bool
            }
            let cancellation = GraphCancellation(View.self)
            var pairs = IncidencePairs<View.EdgeDescriptor, View.EdgeIdentity>()
            let accept: (View.EdgeDescriptor) -> Bool = { edge in
                // Endpoint comparison or the identity getter itself can cancel the task.
                guard let identity = cancellation.checkedRead(view.edgeIdentity(of: edge)) else { return false }
                return pairs.insert(edge, identity: identity)
            }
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
