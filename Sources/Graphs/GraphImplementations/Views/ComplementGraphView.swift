#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    import OrderedCollections

    /// A view of a graph that represents its complement.
    ///
    /// The complement graph contains all edges that are not present in the original graph.
    /// This is useful for algorithms that need to work with the complement of a graph.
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

        // A cancelled lookup can look like a missing edge. Never turn it into a step.
        @inlinable
        func missingEdge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard !cancellation.hasRunOut, source != destination, base.edge(from: source, to: destination) == nil,
                !cancellation.hasRunOut
            else { return nil }
            return .init(source: source, destination: destination)
        }

        @inlinable
        func nextEdge(from source: VertexDescriptor, in destinations: inout Base.Vertices.Iterator?) -> EdgeDescriptor? {
            while !cancellation.hasRunOut, let destination = destinations?.next() {
                if let edge = missingEdge(from: source, to: destination) { return edge }
            }
            destinations = nil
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

    extension ComplementGraphView: EdgeListGraph {
        public struct Edges: Sequence {
            @usableFromInline let graph: ComplementGraphView

            @inlinable init(base: Base) { self.init(graph: .init(base: base)) }
            @inlinable init(graph: ComplementGraphView) { self.graph = graph }

            @inlinable
            public func makeIterator() -> Iterator { Iterator(graph: graph) }

            /// The first source discovers the destinations. Each later row can replay
            /// those same vertices without asking the base for a second sequence.
            @usableFromInline
            struct VertexReplay {
                @usableFromInline var seen: [VertexDescriptor] = []
                @usableFromInline var source = 0
                @usableFromInline var destination = 0

                @inlinable init() {}

                @inlinable
                mutating func next(from iterator: inout Base.Vertices.Iterator) -> (VertexDescriptor, VertexDescriptor)? {
                    if source == 0, let vertex = iterator.next() {
                        seen.append(vertex)
                        return (seen[0], vertex)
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
                    if Base.Vertices.self is any Collection.Type {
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
                    if !(Base.Vertices.self is any Collection.Type), replay != nil {
                        while !graph.cancellation.hasRunOut, let (source, destination) = replay?.next(from: &outer) {
                            if let edge = graph.missingEdge(from: source, to: destination) { return edge }
                        }
                        finished = true
                        return nil
                    }
                    while true {
                        if let source = currentSource, let edge = graph.nextEdge(from: source, in: &inner) {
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
        /// Each iterator requests one vertex sequence. Collections are reused directly.
        /// Other sequences are buffered as they are read, using up to O(V) extra space.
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
            @usableFromInline let source: VertexDescriptor

            @inlinable
            init(base: Base, source: Base.VertexDescriptor) {
                self.init(graph: .init(base: base), source: source)
            }

            @inlinable
            init(graph: ComplementGraphView, source: VertexDescriptor) {
                self.graph = graph
                self.source = source
            }

            /// Only a listed vertex has missing edges. A collection can be checked and then read again.
            /// Any other listing is read once, so the vertices ahead of the source wait in the iterator.
            @inlinable
            public func makeIterator() -> Iterator {
                let vertices = graph.base.vertices()
                var destinations = vertices.makeIterator()
                if Base.Vertices.self is any Collection.Type {
                    return Iterator(graph: graph, source: source, it: vertices.contains(source) ? destinations : nil)
                }
                var earlier: [VertexDescriptor] = []
                while let vertex = destinations.next() {
                    if vertex == source { return Iterator(graph: graph, source: source, earlier: earlier[...], it: destinations) }
                    earlier.append(vertex)
                }
                return Iterator(graph: graph, source: source, it: nil)
            }

            public struct Iterator: IteratorProtocol {
                @usableFromInline let graph: ComplementGraphView
                @usableFromInline let source: VertexDescriptor
                @usableFromInline var earlier: ArraySlice<VertexDescriptor>
                @usableFromInline var it: Base.Vertices.Iterator?

                @inlinable
                init(base: Base, source: Base.VertexDescriptor, it: Base.Vertices.Iterator) {
                    self.init(graph: .init(base: base), source: source, it: it)
                }

                @inlinable
                init(
                    graph: ComplementGraphView,
                    source: VertexDescriptor,
                    earlier: ArraySlice<VertexDescriptor> = [],
                    it: Base.Vertices.Iterator?
                ) {
                    self.graph = graph
                    self.source = source
                    self.earlier = earlier
                    self.it = it
                }

                @inlinable
                @inline(__always)
                public mutating func next() -> EdgeDescriptor? {
                    while !graph.cancellation.hasRunOut, let destination = earlier.popFirst() {
                        if let edge = graph.missingEdge(from: source, to: destination) { return edge }
                    }
                    // An interrupted row must not resume with the vertices it still holds.
                    earlier = []
                    return graph.nextEdge(from: source, in: &it)
                }
            }
        }

        /// Returns the missing edges from a vertex to the other vertices, in vertex order.
        ///
        /// A vertex outside the graph has none. Each iterator requests one vertex sequence. If that is
        /// not a collection, the iterator first reads it up to the vertex, using up to O(V) extra space.
        @inlinable
        public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges { .init(graph: self, source: vertex) }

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

    extension ComplementGraphView: EdgeLookupGraph {
        /// Returns the edge between two vertices that have none in the base graph.
        /// - Complexity: Two membership checks on a collection or one pass over a vertex sequence,
        ///   followed by at most one edge lookup in the base graph.
        @inlinable
        public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
            guard !cancellation.hasRunOut, source != destination, !cancellation.hasRunOut else { return nil }
            let vertices = base.vertices()
            if Base.Vertices.self is any Collection.Type, !cancellation.enabled {
                guard vertices.contains(source), vertices.contains(destination) else { return nil }
                return missingEdge(from: source, to: destination)
            }

            // A single-pass listing can yield the destination before the source.
            var foundSource = false
            var foundDestination = false
            var iterator = vertices.makeIterator()
            while !cancellation.hasRunOut, let vertex = iterator.next(), !cancellation.hasRunOut {
                if !foundSource, vertex == source { foundSource = true }
                if !foundDestination, vertex == destination { foundDestination = true }
                if foundSource && foundDestination { return missingEdge(from: source, to: destination) }
            }
            return nil
        }
    }

    extension ComplementGraphView: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}

    extension ComplementGraphView: CustomStringConvertible {
        /// One line per vertex with the vertices it is not connected to, such as `A → D`.
        public var description: String { viewText() }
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
