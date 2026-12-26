/// A view of a graph that ends every vertex and edge sequence once the current task is cancelled.
///
/// An algorithm that reads the view soon runs out of work, because no vertex leads any further. What it returns then
/// is incomplete, so use ``Graph/withTaskCancellation(_:)``, which replaces such a result with an error.
public struct CancellableGraphView<Base: Graph>: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The underlying graph, which does not react to cancellation.
    public let base: Base

    @inlinable
    init(base: Base) {
        self.base = base
    }

    /// A sequence that ends early once the current task is cancelled.
    public struct Elements<Source: Sequence>: Sequence {
        @usableFromInline let source: Source?

        // Each stage may run user code that cancels the task, even before the first element.
        @inlinable
        init(_ source: @autoclosure () -> Source) {
            self.source = Task.isCancelled ? nil : source()
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(Task.isCancelled ? nil : source?.makeIterator())
        }

        // `contains(_:)` asks for this shortcut before it reads the elements, so a hashed base stays fast behind the view.
        @inlinable
        public func _customContainsEquatableElement(_ element: Source.Element) -> Bool? {
            guard !Task.isCancelled, let source else { return false }
            guard let contains = source._customContainsEquatableElement(element) else { return nil }
            return contains && !Task.isCancelled
        }

        /// Stops before a cancelled read and discards an element if producing it cancelled the task.
        public struct Iterator: IteratorProtocol {
            @usableFromInline var source: Source.Iterator?

            @inlinable
            init(_ source: Source.Iterator?) {
                self.source = source
            }

            @inlinable
            public mutating func next() -> Source.Element? {
                guard !Task.isCancelled, let element = source?.next(), !Task.isCancelled else {
                    source = nil
                    return nil
                }
                return element
            }
        }
    }
}

extension Graph {
    /// Runs algorithms on this graph so that cancelling the current task stops them.
    ///
    /// The closure receives a graph view whose vertex and edge sequences end when the current task is cancelled.
    /// When you build a graph product from that view, either factor can opt the entire product into cancellation.
    /// This also applies to buffered rows, memoized views and searches started on the product.
    /// An interrupted vertex count, edge count or degree on the view returns zero
    /// inside the closure. The enclosing call throws once the closure finishes.
    ///
    /// ```swift
    /// let ranking = Task {
    ///     try network.withTaskCancellation { network in
    ///         network.centrality(using: .betweenness())
    ///     }
    /// }
    /// ranking.cancel()  // The task throws CancellationError soon after.
    /// ```
    ///
    /// Return finished results from the closure. The view and lazy sequences that read it can end early without an error
    /// when they are used after the closure returns. A closure that builds its own child tasks has to check them itself.
    ///
    /// The algorithms in this library also stop while they compute on data they have already read. An algorithm of your
    /// own that copies the graph first only stops where it reads the graph again.
    ///
    /// - Parameter body: The work to perform on the view. Adapt a cost for the original graph with
    ///   ``CancellableGraphView/costFromBase(_:)``.
    /// - Returns: The result of `body`, which is complete.
    /// - Throws: `CancellationError` when the task was cancelled before `body` finished, or the error that `body` throws.
    @inlinable
    public func withTaskCancellation<Result>(_ body: (CancellableGraphView<Self>) throws -> Result) throws -> Result {
        try Task.checkCancellation()
        do {
            let result = try body(CancellableGraphView(base: self))
            try Task.checkCancellation()
            return result
        } catch {
            // The closure may have failed only because the graph seemed to end.
            try Task.checkCancellation()
            throw error
        }
    }
}

extension CancellableGraphView: Sendable where Base: Sendable {}

extension CancellableGraphView: VertexListGraph where Base: VertexListGraph {
    @inlinable
    public func vertices() -> Elements<Base.Vertices> { Elements(base.vertices()) }

    @inlinable
    public var vertexCount: Int { GraphCancellation(Self.self).readCount(base.vertexCount) ?? 0 }
}

extension CancellableGraphView: EdgeListGraph where Base: EdgeListGraph {
    @inlinable
    public func edges() -> Elements<Base.Edges> { Elements(base.edges()) }

    @inlinable
    public var edgeCount: Int { GraphCancellation(Self.self).readCount(base.edgeCount) ?? 0 }
}

extension CancellableGraphView: IncidenceGraph where Base: IncidenceGraph {
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> Elements<Base.OutgoingEdges> { Elements(base.outgoingEdges(of: vertex)) }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { base.source(of: edge) }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { base.destination(of: edge) }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { GraphCancellation(Self.self).readCount(base.outDegree(of: vertex)) ?? 0 }
}

extension CancellableGraphView: BidirectionalGraph where Base: BidirectionalGraph {
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> Elements<Base.IncomingEdges> { Elements(base.incomingEdges(of: vertex)) }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { GraphCancellation(Self.self).readCount(base.inDegree(of: vertex)) ?? 0 }

    @inlinable
    public func degree(of vertex: VertexDescriptor) -> Int {
        // Forwarding the entire degree query hides the boundary between the two reads.
        guard !Task.isCancelled else { return 0 }
        let paired = base.isUndirected
        guard !Task.isCancelled else { return 0 }
        return base.degree(of: vertex, isUndirected: paired, cancellation: GraphCancellation(Self.self))
    }
}

extension CancellableGraphView: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    @inlinable
    public var exposesBothIncidences: Bool { base.exposesBothIncidences }
}

extension CancellableGraphView: AdjacencyGraph where Base: AdjacencyGraph {
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> Elements<Base.AdjacentVertices> { Elements(base.adjacentVertices(of: vertex)) }
}

extension CancellableGraphView: EdgeLookupGraph where Base: EdgeLookupGraph {
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard !Task.isCancelled else { return nil }
        let edge = base.edge(from: source, to: destination)
        return Task.isCancelled ? nil : edge
    }
}

extension CancellableGraphView: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both positions together, discarding the pair if generation is cancelled.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        guard !Task.isCancelled else { return (nil, nil) }
        let pair = base.binaryEdges(of: vertex)
        return Task.isCancelled ? (nil, nil) : pair
    }

    /// The left edge while the task is active.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        guard !Task.isCancelled else { return nil }
        let edge = base.leftEdge(of: vertex)
        return Task.isCancelled ? nil : edge
    }

    /// The right edge while the task is active.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        guard !Task.isCancelled else { return nil }
        let edge = base.rightEdge(of: vertex)
        return Task.isCancelled ? nil : edge
    }
}

extension CancellableGraphView: BipartiteGraph where Base: BipartiteGraph {
    @inlinable
    public func leftPartition() -> Elements<Base.PartitionVertices> { Elements(base.leftPartition()) }

    @inlinable
    public func rightPartition() -> Elements<Base.PartitionVertices> { Elements(base.rightPartition()) }

    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension CancellableGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension CancellableGraphView: EdgePropertyGraph where Base: EdgePropertyGraph {
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension CancellableGraphView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension CancellableGraphView {
    /// Adapts a cost of the underlying graph for use on this view.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

extension CancellableGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension CancellableGraphView: Tree where Base: Tree {}

extension CancellableGraphView: RootedTree where Base: RootedTree {
    /// The original tree's root.
    public var root: VertexDescriptor { base.root }
}

extension CancellableGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base. Algorithms processing this
    /// collection directly should check for cancellation between vertices.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}
