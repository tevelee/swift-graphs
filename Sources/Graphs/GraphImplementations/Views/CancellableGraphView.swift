/// A view of a graph that ends every vertex and edge sequence once the current task is cancelled.
///
/// An algorithm that reads the view soon runs out of work, because no vertex leads any further. What it returns then
/// is incomplete, so use ``Graph/withTaskCancellation(_:)``, which replaces such a result with an error.
public struct CancellableGraphView<Base: Graph>: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The underlying graph, which does not react to cancellation.
    public let base: Base

    // Keep base unchanged for callers that also need the plain graph.
    @usableFromInline let checked: CheckedReads<Base>?
    @inlinable var readingBase: Base { checked?.value ?? base }

    @inlinable
    init(base: Base) {
        self.base = base
        checked = CheckedReads.checking(base)
    }

    /// A sequence that ends early once the current task is cancelled.
    ///
    /// The sequence and its iterator can each cross tasks when the corresponding
    /// source value is `Sendable`. Cancellation during creation leaves that sequence
    /// or iterator empty. An iterator stopped by cancellation stays exhausted
    /// even when another task continues the work.
    public struct Elements<Source: Sequence>: Sequence {
        // A memoized view can retry a single-pass row even when the provider
        // cancelled while returning it. Public readers must discard that result.
        @usableFromInline let retainedSource: Source?
        @usableFromInline let interrupted: Bool
        @inlinable var source: Source? { interrupted ? nil : retainedSource }

        // Each stage may run user code that cancels the task, even before the first element.
        @inlinable
        init(_ source: @autoclosure () -> Source) {
            retainedSource = Task.isCancelled ? nil : source()
            interrupted = Task.isCancelled
        }

        @inlinable
        public func makeIterator() -> Iterator {
            guard let source else { return Iterator(nil) }
            return Iterator(GraphCancellation(enabled: true).checkedRead(source.makeIterator()))
        }

        // `contains(_:)` asks for this shortcut before it reads the elements, so a hashed base stays fast behind the view.
        @inlinable
        public func _customContainsEquatableElement(_ element: Source.Element) -> Bool? {
            guard !Task.isCancelled, let source else { return false }
            let result = storedVertexMembership(
                element,
                in: source,
                cancellation: GraphCancellation(enabled: true),
                fallback: source._customContainsEquatableElement(element)
            )
            guard let contains = result else { return nil }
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
                checkedNext { $0?.next() }
            }

            @inlinable
            mutating func checkedNext<Value>(_ read: (inout Source.Iterator?) -> Value?) -> Value? {
                guard !Task.isCancelled, let element = read(&source), !Task.isCancelled else {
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
    /// Filters and outgoing sorts stop inside a row read even when the graph was filtered,
    /// ordered or reversed before entering this closure. A memoized filter or sort
    /// keeps its input for another attempt while the vertex remains in the cache.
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
    /// - Returns: The result of `body`. A search can still stop at a work limit.
    ///   Check the search's completion flag before treating a missing distance as unreachable.
    /// - Throws: `CancellationError` if the task is already cancelled on entry or cancellation is
    ///   detected when `body` returns or throws. Otherwise, any error thrown by `body` propagates.
    ///   Writes to caller-owned maps and effects of observers can survive cancellation.
    @inlinable
    public func withTaskCancellation<Result>(_ body: (CancellableGraphView<Self>) throws -> Result) throws -> Result {
        try GraphCancellation(enabled: true).checking { try body(CancellableGraphView(base: self)) }
    }
}

extension CancellableGraphView: Sendable where Base: Sendable {}
extension CancellableGraphView.Elements: Sendable where Source: Sendable {}
extension CancellableGraphView.Elements.Iterator: Sendable where Source.Iterator: Sendable {}

extension CancellableGraphView: VertexListGraph where Base: VertexListGraph {
    @inlinable
    public func vertices() -> Elements<Base.Vertices> { Elements(readingBase.vertices()) }

    @inlinable
    public var vertexCount: Int { GraphCancellation(Self.self).readCount(readingBase.vertexCount) ?? 0 }
}

extension CancellableGraphView: EdgeListGraph where Base: EdgeListGraph {
    @inlinable
    public func edges() -> Elements<Base.Edges> { Elements(readingBase.edges()) }

    @inlinable
    public var edgeCount: Int { GraphCancellation(Self.self).readCount(readingBase.edgeCount) ?? 0 }
}

extension CancellableGraphView: IncidenceGraph where Base: IncidenceGraph {
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> Elements<Base.OutgoingEdges> { Elements(readingBase.outgoingEdges(of: vertex)) }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { readingBase.source(of: edge) }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { readingBase.destination(of: edge) }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { GraphCancellation(Self.self).readCount(readingBase.outDegree(of: vertex)) ?? 0 }
}

extension CancellableGraphView: BidirectionalGraph where Base: BidirectionalGraph {
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> Elements<Base.IncomingEdges> { Elements(readingBase.incomingEdges(of: vertex)) }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { GraphCancellation(Self.self).readCount(readingBase.inDegree(of: vertex)) ?? 0 }

    @inlinable
    public func degree(of vertex: VertexDescriptor) -> Int {
        // Forwarding the entire degree query hides the boundary between the two reads.
        guard !Task.isCancelled else { return 0 }
        return readingBase.degree(of: vertex, cancellation: GraphCancellation(Self.self))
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
    public func adjacentVertices(of vertex: VertexDescriptor) -> Elements<Base.AdjacentVertices> { Elements(readingBase.adjacentVertices(of: vertex)) }
}

extension CancellableGraphView: EdgeLookupGraph where Base: EdgeLookupGraph {
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard !Task.isCancelled else { return nil }
        let edge = lookupEdge(from: source, to: destination)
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
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        indexedValue(base.partition(of: vertex), or: nil)
    }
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

// A single read can scan a filter or buffer and sort an entire row.
// Apply the policy inside these views before asking for the first element.
private protocol CancellableReads {
    func checkingReads() -> Self
}

// Only a directly wrapped producer can be resumed here. Views with their
// own cancellation logic can instead return a partial computed result.
extension CancellableGraphView.Elements: DirectRowInput {
    static var retainsCursor: Bool {
        // A provider can hand out even an array just once. Only skip known
        // repeatable storage and views with their own retry policy.
        !(Base.self is any RepeatableIncidenceRows.Type)
            && !(Base.self is any CancellableReads.Type) && !GraphCancellation(Base.self).enabled
    }
}

extension FilteredGraphView: CancellableReads {
    fileprivate func checkingReads() -> Self { checkingPredicates() }

    @usableFromInline
    func checkingPredicates() -> Self {
        guard !cancellation.enabled else { return self }
        // Start with a checked input so each chained predicate captures
        // the checked selection. Keep the original single-pass readers.
        var copy: Self
        if let checkedChain {
            copy = checkedChain()
        } else if let input = checkedInput(base) {
            copy = Self(base: input, includeVertex: includeVertex, includeEdge: includeEdge)
            copy.remainingVertexRule = remainingVertexRule
            copy.retainedEndpoints = retainedEndpoints
        } else {
            copy = self
        }
        copy.inputs = inputs
        copy.filtersEdges = filtersEdges
        copy.filtersOnlyEdges = filtersOnlyEdges
        copy.checkEndpoints(using: GraphCancellation(enabled: true))
        if filtersOnlyEdges { copy.includeEndpoint = copy.includeVertex }
        return copy
    }
}

extension SelectedEdges: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(view.checkingReads()) }
}

extension InducedSubgraph: CancellableReads {
    fileprivate func checkingReads() -> Self {
        // Keep the original selection. Intersecting again could consume a
        // single-pass vertex listing before the caller reads the first row.
        var copy = Self(base: checkedInput(base) ?? base, selected: selected)
        copy.rowCancellation = GraphCancellation(enabled: true)
        return copy
    }
}

extension OrderedIncidences: CancellableReads {
    fileprivate func checkingReads() -> Self {
        // An earlier filter or sort can do work before collection sees any edge.
        let input = checkedInput(base) ?? base
        return Self(base: input, cancellation: GraphCancellation(enabled: true), sort: sort)
    }
}

extension MemoizedGraph.Cache {
    // When the input has its own checked view, that view owns any interrupted
    // cursor. Its empty result on cancellation is never a row to replay.
    var inputChecksCancellation: Bool { Base.self is any CancellableReads.Type }
}

extension MemoizedGraph: CancellableReads {
    fileprivate func checkingReads() -> Self {
        var copy = self
        copy.checked = CheckedReads(checkedInput(base) ?? base)
        return copy
    }
}

// These views forward row reads. Reuse any validated metadata and
// avoid rebuilding indexes or evaluating properties on entry.
extension ReversedGraphView: CancellableReads where Base: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(base: base.checkingReads()) }
}

extension UndirectedGraphView: CancellableReads {
    private init(checking view: Self) {
        // The base can finish its outgoing row and cancel in the same pull.
        // Check before switching directions even when the base has no policy.
        base = checkedInput(view.base) ?? view.base
        cancellation = GraphCancellation(enabled: true)
        // Checking for split pairs again can run the filter before the first read.
        paired = view.paired
    }

    fileprivate func checkingReads() -> Self { Self(checking: self) }
}

extension ComputedVertexPropertyGraph: CancellableReads where Base: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(base: base.checkingReads(), compute: compute) }
}

extension ComputedEdgePropertyGraph: CancellableReads where Base: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(base: base.checkingReads(), compute: compute) }
}

extension IncomingEdgeIndex: CancellableReads where Base: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(base: base.checkingReads(), incoming: incoming) }
}

extension DAGView: CancellableReads where Base: CancellableReads {
    fileprivate func checkingReads() -> Self { Self(base: base.checkingReads(), topologicalOrder: topologicalOrder) }
}

extension BipartiteGraphView: CancellableReads where Base: CancellableReads {
    private init(checking view: Self) {
        base = view.base.checkingReads()
        left = view.left
        right = view.right
    }

    fileprivate func checkingReads() -> Self { Self(checking: self) }
}

private func checkedInput<Base>(_ base: Base) -> Base? {
    (base as? any CancellableReads)?.checkingReads() as? Base
}

// Box only the views that need their own policy. Other graph types
// retain one copy of the original base.
@usableFromInline
final class CheckedReads<Base> {
    @usableFromInline let value: Base

    fileprivate init(_ value: Base) { self.value = value }

    @usableFromInline
    static func checking(_ base: Base) -> CheckedReads? {
        checkedInput(base).map(CheckedReads.init)
    }
}

extension CheckedReads: Sendable where Base: Sendable {}

extension MemoizedGraph {
    @usableFromInline
    func checkedRow(at vertex: VertexDescriptor, incoming: Bool) -> [EdgeDescriptor]? {
        // Direct inputs use the normal cache lookup. Probing twice can run
        // a vertex's hash or equality callback twice on a miss.
        guard cache.capture == .paired || Base.self is any RowLookup.Type else { return nil }
        let policy = GraphCancellation(enabled: true)
        guard !policy.hasRunOut else { return [] }
        let revision = cache.revision
        if let hit = cache.retained(incoming ? cache.incoming : cache.outgoing, at: vertex) {
            return policy.hasRunOut ? [] : hit.edges
        }
        guard !policy.hasRunOut else { return [] }
        let graph = graphForMiss(since: revision)
        // Reuse the same readers as a nested cache. They preserve the
        // interrupted input and publish only completed rows.
        if cache.capture == .paired, let paired = graph.pairedRowReader(at: vertex) {
            return paired(incoming, policy)
        }
        let reader = directedRowReader(graph, at: vertex, incoming: incoming)
        return reader?(incoming, policy)
    }
}
