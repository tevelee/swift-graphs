#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import OrderedCollections

    /// A view of a graph that represents its complement.
    ///
    /// The complement has one edge for each ordered pair of distinct vertices with no edge in the base.
    /// Repeating a vertex in the listing does not add parallel edges.
    /// The original vertices keep their properties, so `blocked.complement().vertexMap(of: Name.self)`
    /// can label the available destinations. Complement edges have no base edge to read from.
    /// Use `withEdgeProperty(for:_:)` to compute their properties.
    public struct ComplementGraphView<
        Base: EdgeLookupGraph & VertexListGraph
    >: Graph
    where
        Base.VertexDescriptor: Hashable
    {
        public typealias VertexDescriptor = Base.VertexDescriptor

        /// An edge descriptor in the complement graph view.
        public struct EdgeDescriptor: Hashable {
            /// The source vertex of the edge.
            public let source: VertexDescriptor
            /// The destination vertex of the edge.
            public let destination: VertexDescriptor

            /// Creates a descriptor for the edge between two vertices.
            @inlinable
            public init(source: VertexDescriptor, destination: VertexDescriptor) {
                self.source = source
                self.destination = destination
            }
        }

        /// The underlying graph.
        public let base: Base

        @usableFromInline let cancellation = GraphCancellation(Base.self)

        @usableFromInline let distinctListing = Base.Vertices.self is any IndexedVertexListing.Type || Base.Vertices.self == Set<VertexDescriptor>.self

        // A cancelled lookup can look like a missing edge. Never turn it into a step.
        @inlinable
        func missingEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard !cancellation.hasRunOut, source != destination, !cancellation.hasRunOut,
                base.edge(from: source, to: destination) == nil,
                !cancellation.hasRunOut
            else { return nil }
            return .init(source: source, destination: destination)
        }

        /// One endpoint stays fixed while the other ranges over the vertex listing.
        @usableFromInline
        enum Endpoint {
            case source(VertexDescriptor)
            case destination(VertexDescriptor)

            @inlinable
            var vertex: VertexDescriptor {
                switch self {
                    case .source(let vertex), .destination(let vertex): vertex
                }
            }
        }

        @inlinable
        func missingEdge(at endpoint: Endpoint, other: VertexDescriptor) -> EdgeDescriptor? {
            switch endpoint {
                case .source(let source): missingEdge(from: source, to: other)
                case .destination(let destination): missingEdge(from: other, to: destination)
            }
        }

        @inlinable
        func nextEdge(at endpoint: Endpoint, in vertices: inout Base.Vertices.Iterator?) -> EdgeDescriptor? {
            while !cancellation.hasRunOut, let other = vertices?.next() {
                if let edge = missingEdge(at: endpoint, other: other) { return edge }
            }
            vertices = nil
            return nil
        }

        /// Creates a new complement graph view.
        ///
        /// - Parameter base: The underlying graph to create the complement of
        @inlinable
        public init(base: Base) {
            self.base = base
        }
    }

    extension ComplementGraphView: Sendable where Base: Sendable {}
    extension ComplementGraphView.EdgeDescriptor: Sendable where Base.VertexDescriptor: Sendable {}

    extension ComplementGraphView: VertexListGraph {
        public typealias Vertices = Base.Vertices

        @inlinable
        public func vertices() -> Vertices { base.vertices() }

        @inlinable
        public var vertexCount: Int { base.vertexCount }
    }

    extension ComplementGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
        /// Reads the properties of the same vertex in the base graph.
        @inlinable
        public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
    }

    extension ComplementGraphView: EdgeListGraph {
        public struct Edges: Sequence {
            @usableFromInline let graph: ComplementGraphView

            @inlinable init(base: Base) { self.init(graph: .init(base: base)) }
            @inlinable init(graph: ComplementGraphView) { self.graph = graph }

            /// Checks just this ordered pair, including membership of both vertices.
            @inlinable
            public func _customContainsEquatableElement(_ element: EdgeDescriptor) -> Bool? {
                graph.edge(from: element.source, to: element.destination) != nil
            }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(graph: graph) }

            /// The first source discovers the destinations. Each later row can replay
            /// those same vertices without asking the base for a second sequence.
            @usableFromInline
            struct VertexReplay {
                @usableFromInline var seen: OrderedSet<VertexDescriptor> = []
                @usableFromInline var source = 0
                @usableFromInline var destination = 0

                @inlinable init() {}

                @inlinable
                mutating func next(from iterator: inout Base.Vertices.Iterator, cancellation: GraphCancellation) -> (VertexDescriptor, VertexDescriptor)? {
                    while source == 0, !cancellation.hasRunOut, let vertex = iterator.next(), !cancellation.hasRunOut {
                        if seen.append(vertex).inserted { return (seen[0], vertex) }
                    }
                    if source == 0 || destination == seen.count {
                        source += 1
                        destination = 0
                    }
                    guard source < seen.count else { return nil }
                    defer { destination += 1 }
                    return (seen[source], seen[destination])
                }
            }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let graph: ComplementGraphView
                @usableFromInline let vertices: Base.Vertices?
                @usableFromInline var outer: Base.Vertices.Iterator
                @usableFromInline var inner: Base.Vertices.Iterator?
                @usableFromInline var currentSource: VertexDescriptor?
                @usableFromInline var replay: VertexReplay?
                @usableFromInline var finished = false

                @inlinable
                init(graph: ComplementGraphView) {
                    self.graph = graph
                    let vertices = graph.base.vertices()
                    outer = vertices.makeIterator()
                    if graph.distinctListing, Base.Vertices.self is any Collection.Type {
                        self.vertices = vertices
                    } else {
                        self.vertices = nil
                        replay = VertexReplay()
                    }
                }

                @inlinable
                init(base: Base, outer: Base.Vertices.Iterator, inner: Base.Vertices.Iterator?, currentSource: Base.VertexDescriptor?) {
                    graph = .init(base: base)
                    vertices = nil
                    self.outer = outer
                    self.inner = inner
                    self.currentSource = currentSource
                }

                @inlinable
                @inline(__always)
                public mutating func next() -> EdgeDescriptor? {
                    guard !finished else { return nil }
                    if replay != nil {
                        let cancellation = graph.cancellation
                        while !cancellation.hasRunOut, let (source, destination) = replay?.next(from: &outer, cancellation: cancellation) {
                            if let edge = graph.missingEdge(from: source, to: destination) { return edge }
                        }
                        finished = true
                        return nil
                    }
                    while true {
                        if let source = currentSource, let edge = graph.nextEdge(at: .source(source), in: &inner) {
                            return edge
                        }
                        guard !graph.cancellation.hasRunOut, let source = outer.next(), !graph.cancellation.hasRunOut else {
                            finished = true
                            return nil
                        }
                        currentSource = source
                        inner = vertices?.makeIterator() ?? graph.base.vertices().makeIterator()
                    }
                }
            }
        }

        /// Enumerates missing ordered pairs of distinct vertices in source order.
        /// Checking `contains(_:)` uses one endpoint query instead of enumerating pairs.
        /// Each iterator requests one vertex sequence. Indexed collections of distinct vertices
        /// are reused directly. Other listings buffer distinct vertices as needed in O(V) space.
        @inlinable
        public func edges() -> Edges { .init(graph: self) }

        @inlinable
        public var edgeCount: Int {
            let count = edges().reduce(0) { acc, _ in acc + 1 }
            return cancellation.hasRunOut ? 0 : count
        }
    }

    extension ComplementGraphView: IncidenceGraph {
        public struct OutgoingEdges: Sequence {
            @usableFromInline let graph: ComplementGraphView
            @usableFromInline let endpoint: Endpoint

            @inlinable
            init(base: Base, source: Base.VertexDescriptor) {
                self.init(graph: .init(base: base), endpoint: .source(source))
            }

            @inlinable
            init(graph: ComplementGraphView, endpoint: Endpoint) {
                self.graph = graph
                self.endpoint = endpoint
            }

            /// Check membership directly when possible. Otherwise keep the distinct prefix
            /// so that a single-pass source can resume after the queried vertex.
            @inlinable
            public func makeIterator() -> Iterator {
                let vertices = graph.base.vertices()
                if graph.distinctListing, !graph.cancellation.hasRunOut,
                    let present = vertices._customContainsEquatableElement(endpoint.vertex)
                {
                    let include = present && !graph.cancellation.hasRunOut
                    return Iterator(graph: graph, endpoint: endpoint, it: include ? vertices.makeIterator() : nil)
                }
                var candidates = vertices.makeIterator()
                var earlier: OrderedSet<VertexDescriptor> = []
                while !graph.cancellation.hasRunOut, let vertex = candidates.next(), !graph.cancellation.hasRunOut {
                    guard let matches = graph.cancellation.checkedRead(vertex == endpoint.vertex) else { break }
                    if matches { return Iterator(graph: graph, endpoint: endpoint, earlier: earlier, it: candidates) }
                    earlier.append(vertex)
                }
                return Iterator(graph: graph, endpoint: endpoint, it: nil)
            }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let graph: ComplementGraphView
                @usableFromInline let endpoint: Endpoint
                @usableFromInline var seen: OrderedSet<VertexDescriptor>
                @usableFromInline var position = 0
                @usableFromInline var it: Base.Vertices.Iterator?

                @inlinable
                init(base: Base, source: Base.VertexDescriptor, it: Base.Vertices.Iterator) {
                    self.init(graph: .init(base: base), endpoint: .source(source), it: it)
                }

                @inlinable
                init(
                    graph: ComplementGraphView,
                    endpoint: Endpoint,
                    earlier: OrderedSet<VertexDescriptor> = [],
                    it: Base.Vertices.Iterator?
                ) {
                    self.graph = graph
                    self.endpoint = endpoint
                    self.seen = earlier
                    self.it = it
                }

                @inlinable
                @inline(__always)
                public mutating func next() -> EdgeDescriptor? {
                    while !graph.cancellation.hasRunOut {
                        if position == seen.count {
                            if graph.distinctListing { return graph.nextEdge(at: endpoint, in: &it) }
                            guard let vertex = it?.next(), !graph.cancellation.hasRunOut else { break }
                            guard seen.append(vertex).inserted else { continue }
                        }
                        let other = seen[position]
                        position += 1
                        if let edge = graph.missingEdge(at: endpoint, other: other) { return edge }
                    }
                    // An interrupted row must not resume with the vertices it still holds.
                    position = seen.count
                    it = nil
                    return nil
                }
            }
        }

        /// Returns the missing edges from a vertex to the other vertices, in vertex order.
        ///
        /// A vertex outside the graph has none. Each iterator requests one vertex sequence.
        /// Without indexed membership, it reads up to the source before yielding an edge
        /// and remembers distinct destinations in O(V) space.
        @inlinable
        public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges { .init(graph: self, endpoint: .source(vertex)) }

        @inlinable
        public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.source }

        @inlinable
        public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { edge.destination }

        @inlinable
        public func outDegree(of vertex: VertexDescriptor) -> Int {
            let count = outgoingEdges(of: vertex).reduce(0) { acc, _ in acc + 1 }
            return cancellation.hasRunOut ? 0 : count
        }
    }

    extension ComplementGraphView: BidirectionalGraph {
        /// Returns missing edges into the vertex in the order their sources first appear.
        ///
        /// A vertex outside the graph has none. Each iterator requests one vertex sequence.
        /// Without indexed membership, it reads up to the destination before yielding an edge
        /// and remembers distinct sources in O(V) space.
        @inlinable
        public func incomingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
            OutgoingEdges(graph: self, endpoint: .destination(vertex))
        }

        /// Counts distinct other vertices that have no edge to this vertex in the base.
        @inlinable
        public func inDegree(of vertex: VertexDescriptor) -> Int {
            let count = incomingEdges(of: vertex).reduce(0) { acc, _ in acc + 1 }
            return cancellation.hasRunOut ? 0 : count
        }
    }

    extension ComplementGraphView: EdgeLookupGraph {
        /// Returns the edge between two vertices that have none in the base graph.
        /// - Complexity: Two membership checks on an indexed listing or collection,
        ///   or one pass over a vertex sequence,
        ///   followed by at most one edge lookup in the base graph.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard !cancellation.hasRunOut, source != destination, !cancellation.hasRunOut else { return nil }
            let vertices = base.vertices()
            if Base.Vertices.self is any Collection.Type, !cancellation.enabled {
                guard vertices.contains(source), vertices.contains(destination) else { return nil }
                return missingEdge(from: source, to: destination)
            }

            // Grids and wrappers around indexed vertices can check membership
            // without being collections. A buffered filter may decline the shortcut.
            if distinctListing, !cancellation.hasRunOut, let hasSource = vertices._customContainsEquatableElement(source) {
                guard hasSource, !cancellation.hasRunOut else { return nil }
                if let hasDestination = vertices._customContainsEquatableElement(destination) {
                    return hasDestination ? missingEdge(from: source, to: destination) : nil
                }
            }

            // A single-pass listing can yield the destination before the source.
            var foundSource = false
            var foundDestination = false
            var iterator = vertices.makeIterator()
            while !cancellation.hasRunOut, let vertex = iterator.next(), !cancellation.hasRunOut {
                if !foundSource, vertex == source { foundSource = true }
                guard !cancellation.hasRunOut else { return nil }
                if !foundDestination, vertex == destination { foundDestination = true }
                if foundSource && foundDestination { return missingEdge(from: source, to: destination) }
            }
            return nil
        }
    }

    extension ComplementGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

    extension ComplementGraphView: CustomStringConvertible {
        /// One line per vertex with the vertices it is not connected to, such as `A → D`.
        public var description: String {
            // Asking for outgoingEdges inside a traversal of vertices would consume
            // the same cursor twice when the base supplies a single-pass listing.
            let listed = OrderedSet(cancellation.elements(vertices()))
            return adjacencyText(for: cancellation.elements(listed)) { source in
                cancellation.elements(listed).compactMap { destination in
                    missingEdge(from: source, to: destination).map { "\($0.destination)" }
                }
            }
        }
    }

    // MARK: - Convenience Methods for Creating ComplementGraphView

    extension EdgeLookupGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Returns a view of this graph representing its complement.
        ///
        /// The complement graph contains all possible edges that are not present in the original graph.
        /// - Returns: A `ComplementGraphView` that represents the complement graph
        @inlinable
        public func complement() -> ComplementGraphView<Self> {
            ComplementGraphView(base: self)
        }
    }

    // MARK: - Chaining Support for ComplementGraphView

    extension ComplementGraphView {
        /// Returns the complement of this complement graph (back to original).
        ///
        /// - Returns: The original graph
        @inlinable
        public func complement() -> Base {
            base
        }
    }
#endif
