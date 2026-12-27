// MARK: - Edge lookup

extension ReversedGraphView: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up the original edge with its endpoints swapped.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: destination, to: source)
    }
}

extension UndirectedGraphView: EdgeLookupGraph where Base.VertexDescriptor: Equatable {
    /// Returns the first edge between the vertices in outgoing order. The descriptor points from `source` to `destination`,
    /// whichever way the base graph stores the edge.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        firstEdgeInView(from: source, to: destination)
    }
}

// Both endpoint queries can inspect the same filtered row, including when
// the caller only knows the graph through its protocol constraints.
protocol FilteredRowLookup: Graph where VertexDescriptor: Equatable {
    associatedtype FilterBase: IncidenceGraph where FilterBase.VertexDescriptor == VertexDescriptor, FilterBase.EdgeDescriptor == EdgeDescriptor
    var lookupView: FilteredGraphView<FilterBase> { get }
}

extension FilteredGraphView: EdgeLookupGraph, FilteredRowLookup where Base.VertexDescriptor: Equatable {
    var lookupView: Self { self }

    func matchingEdges(from source: VertexDescriptor, to destination: VertexDescriptor) -> [EdgeDescriptor] {
        guard includesEndpoints(source, destination) else { return [] }
        var matches: [EdgeDescriptor] = []
        _ = scanCandidates(from: source) { vertex, edge in
            if vertex == destination { matches.append(edge) }
            return false  // Keep scanning for parallel edges.
        }
        return cancellation.hasRunOut ? [] : matches
    }

    /// Returns the first visible match in outgoing order, even when an earlier parallel edge is hidden.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        guard includesEndpoints(source, destination) else { return nil }
        return scanCandidates(from: source) { vertex, _ in vertex == destination }
    }

    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @inline(__always)
    func includesEndpoints(_ source: VertexDescriptor, _ destination: VertexDescriptor) -> Bool {
        !cancellation.hasRunOut && includeVertex(source) && !cancellation.hasRunOut
            && includeVertex(destination) && !cancellation.hasRunOut
    }

    #if compiler(>=6.3)
        @export(implementation)
    #else
        @inlinable
    #endif
    @inline(__always)
    func scanCandidates(
        from source: VertexDescriptor,
        stoppingWhen accepts: (VertexDescriptor, EdgeDescriptor) -> Bool
    ) -> EdgeDescriptor? {
        // Check the candidate and both endpoints together. Iterating the
        // filtered row first would evaluate each edge predicate twice.
        func firstMatch(_ next: () -> EdgeDescriptor?) -> EdgeDescriptor? {
            while !cancellation.hasRunOut, let edge = next() {
                guard let pair = checkedEndpoints(of: edge, including: { _ in true }) else { continue }
                if pair.source == source, !cancellation.hasRunOut, accepts(pair.destination, edge) {
                    return cancellation.hasRunOut ? nil : edge
                }
            }
            return nil
        }

        // The retained prefix already supplies raw edges in row order.
        // Select it once instead of checking all iterator sources for every edge.
        if let prefix = inputs?.prefix {
            let element = prefix(source, false, cancellation)
            var position = 0
            return firstMatch {
                defer { position += 1 }
                return element(position)
            }
        }
        if let inputs, inputs.row != nil || inputs.paired != nil {
            var row = OutgoingEdges(base: base, vertex: source, vertexOk: includeVertex, edgeOk: includeEdge)
            row.inputs = inputs
            var iterator = row.makeIterator()
            return firstMatch { iterator.nextInput() }
        }
        var iterator = base.outgoingEdges(of: source).makeIterator()
        return firstMatch { iterator.next() }
    }
}

extension ComputedVertexPropertyGraph: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up the original edge without evaluating the computed property.
    @inlinable public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: source, to: destination)
    }
}

extension ComputedEdgePropertyGraph: EdgeLookupGraph where Base: EdgeLookupGraph {
    /// Looks up the original edge without evaluating the computed property.
    @inlinable public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        base.edge(from: source, to: destination)
    }
}

// MARK: - Adjacency

extension ComputedVertexPropertyGraph: AdjacencyGraph where Base: AdjacencyGraph {
    /// Preserves the base graph's choice of neighbors and their order.
    @inlinable public func adjacentVertices(of vertex: VertexDescriptor) -> Base.AdjacentVertices { base.adjacentVertices(of: vertex) }
}

extension ComputedEdgePropertyGraph: AdjacencyGraph where Base: AdjacencyGraph {
    /// Preserves the base graph's choice of neighbors and their order.
    @inlinable public func adjacentVertices(of vertex: VertexDescriptor) -> Base.AdjacentVertices { base.adjacentVertices(of: vertex) }
}

extension DAGView: AdjacencyGraph where Base: AdjacencyGraph {
    /// Preserves the base graph's choice of neighbors and their order.
    @inlinable public func adjacentVertices(of vertex: VertexDescriptor) -> Base.AdjacentVertices { base.adjacentVertices(of: vertex) }
}

extension ReversedGraphView: AdjacencyGraph where Base: BidirectionalGraph & AdjacencyGraph {
    /// Lists the sources of the original incoming edges in incoming order.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        base.predecessors(of: vertex)
    }
}

extension UndirectedGraphView: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists the opposite endpoint of each incidence, including both ends of a loop.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }
}

extension OrderedIncidences: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists destinations in the selected outgoing order.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }
}

extension MirroredBinaryForest: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists the children in mirrored order.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension ComplementGraphView: AdjacencyGraph {
        /// Lists missing destinations in vertex order, skipping the source.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension StateExpandedGraphView: AdjacencyGraph {
        /// Yields the arrival vertex and state for each permitted step.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension CartesianProductGraph: AdjacencyGraph {
        /// Lists the destination of each move in one factor.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension TensorProductGraph: AdjacencyGraph {
        /// Lists the destination of each simultaneous move in both factors.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension StrongProductGraph: AdjacencyGraph {
        /// Lists the destination of each individual or simultaneous move.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }

    extension LexicographicProductGraph: AdjacencyGraph {
        /// Lists the destination of each move between or within copies of the right graph.
        @inlinable
        public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
            successors(of: vertex)
        }
    }
#endif

extension FilteredGraphView: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists destinations of visible outgoing edges as they pass the filter.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        successors(of: vertex)
    }
}

extension InducedSubgraph: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists adjacent vertices inside the selection in outgoing order.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        view.adjacentVertices(of: vertex)
    }
}

extension SelectedEdges: AdjacencyGraph where Base: AdjacencyGraph {
    /// Lists the destination of each retained outgoing edge.
    @inlinable
    public func adjacentVertices(of vertex: VertexDescriptor) -> some Sequence<VertexDescriptor> {
        view.adjacentVertices(of: vertex)
    }
}

// MARK: - Binary positions

extension OrderedIncidences: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both original positions together.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        base.binaryEdges(of: vertex)
    }

    /// Sorting changes iteration order while preserving the original positions.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// The original right edge, even if it now occurs first.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

extension FilteredGraphView: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Filters the two positions independently, preserving gaps in the row.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut, includeVertex(vertex), !cancellation.hasRunOut else { return (nil, nil) }
        let pair = base.binaryEdges(of: vertex)
        let left = visibleChild(pair.left, cancellation: cancellation)
        let right = visibleChild(pair.right, cancellation: cancellation)
        return cancellation.hasRunOut ? (nil, nil) : (left, right)
    }

    /// The left edge if both endpoints and the edge are visible.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut, includeVertex(vertex), !cancellation.hasRunOut else { return nil }
        return visibleChild(base.leftEdge(of: vertex), cancellation: cancellation)
    }

    /// The right edge stays on the right when the left edge is hidden.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? {
        let cancellation = GraphCancellation(Self.self)
        guard !cancellation.hasRunOut, includeVertex(vertex), !cancellation.hasRunOut else { return nil }
        return visibleChild(base.rightEdge(of: vertex), cancellation: cancellation)
    }

    // As in outgoingEdges(of:), the parent has already passed the vertex predicate.
    @inlinable
    func visibleChild(_ edge: EdgeDescriptor?, cancellation: GraphCancellation) -> EdgeDescriptor? {
        guard let edge, !cancellation.hasRunOut, includeEdge(edge),
            !cancellation.hasRunOut, let child = base.destination(of: edge),
            !cancellation.hasRunOut, includeVertex(child), !cancellation.hasRunOut
        else { return nil }
        return edge
    }
}

extension ComputedVertexPropertyGraph: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both original positions together.
    @inlinable public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        base.binaryEdges(of: vertex)
    }

    /// Returns the original left edge, if present.
    @inlinable public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// Returns the original right edge, if present.
    @inlinable public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

extension ComputedEdgePropertyGraph: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both original positions together.
    @inlinable public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        base.binaryEdges(of: vertex)
    }

    /// Returns the original left edge, if present.
    @inlinable public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// Returns the original right edge, if present.
    @inlinable public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

extension DAGView: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both original positions together.
    @inlinable public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        base.binaryEdges(of: vertex)
    }

    /// Returns the original left edge, if present.
    @inlinable public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// Returns the original right edge, if present.
    @inlinable public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

extension BipartiteGraphView: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both original positions together.
    @inlinable public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        base.binaryEdges(of: vertex)
    }

    /// Returns the original left edge, if present.
    @inlinable public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.leftEdge(of: vertex) }

    /// Returns the original right edge, if present.
    @inlinable public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { base.rightEdge(of: vertex) }
}

// MARK: - Declared partitions

extension ReversedGraphView: BipartiteGraph where Base: BipartiteGraph {
    /// Reversing edges leaves the declared left vertices unchanged.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Reversing edges leaves the declared right vertices unchanged.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the vertex's partition in the base graph.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension MemoizedGraph: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the declared left vertices in base order.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the declared right vertices in base order.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the vertex's partition in the base graph.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension FilteredGraphView: BipartiteGraph where Base: BipartiteGraph {
    // Cached partitions may keep supplying vertices after a filter cancels the task.
    @inlinable var partitionFilter: (VertexDescriptor) -> Bool {
        guard cancellation.enabled else { return includeVertex }
        return { [cancellation, includeVertex] vertex in cancellation.checkedRead(includeVertex(vertex)) ?? false }
    }

    /// Returns visible left vertices, including those isolated by the edge filter.
    @inlinable public func leftPartition() -> LazyFilterSequence<Base.PartitionVertices> {
        base.leftPartition().lazy.filter(partitionFilter)
    }

    /// Returns visible right vertices, including those isolated by the edge filter.
    @inlinable public func rightPartition() -> LazyFilterSequence<Base.PartitionVertices> {
        base.rightPartition().lazy.filter(partitionFilter)
    }

    /// Returns the declared partition of a visible vertex, or nil if it is absent.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        guard let side = base.partition(of: vertex), indexedValue(includeVertex(vertex), or: false) else { return nil }
        return side
    }
}

extension ComputedVertexPropertyGraph: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the declared left vertices in base order.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the declared right vertices in base order.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the original partition, including for isolated vertices.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension ComputedEdgePropertyGraph: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the declared left vertices in base order.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the declared right vertices in base order.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the original partition, including for isolated vertices.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension DAGView: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the declared left vertices in base order.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the declared right vertices in base order.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the original partition, including for isolated vertices.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

extension UndirectedGraphView: BipartiteGraph where Base: BipartiteGraph {
    /// Returns the declared left vertices in base order.
    @inlinable public func leftPartition() -> Base.PartitionVertices { base.leftPartition() }

    /// Returns the declared right vertices in base order.
    @inlinable public func rightPartition() -> Base.PartitionVertices { base.rightPartition() }

    /// Returns the original partition, including for isolated vertices.
    @inlinable public func partition(of vertex: VertexDescriptor) -> BipartitePartition? { base.partition(of: vertex) }
}

// MARK: - Costs and property maps

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension FilteredGraphView where Base == GridGraph {
        /// Returns a property map indexed by the original grid coordinates.
        /// Storage includes hidden cells to preserve the grid's row stride.
        @inlinable public func vertexMap<Value>(repeating value: Value) -> GridGraph.VertexMap<Value> {
            base.vertexMap(repeating: value)
        }
    }
#endif

// MARK: - Stored edge values

// A view can expose both edge properties and a stored value. Keep the existing
// property subscript preferred when the caller provides no result type.

extension FilteredGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension ReversedGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension OrderedIncidences: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension MemoizedGraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension BipartiteGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension CancellableGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension ComputedVertexPropertyGraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension ComputedEdgePropertyGraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the stored edge value from the base graph.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge] }
}

extension UndirectedGraphView: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// The original stored value type.
    public typealias Payload = Base.Payload
    /// Reads the same stored value in either orientation.
    @_disfavoredOverload
    @inlinable public subscript(edge: EdgeDescriptor) -> Payload { base[edge.base] }
}

// MARK: - Forests

// Removing vertices or edges preserves unique parentage. A filter on an
// undirected graph can instead keep a mixture of single and paired incidences.
extension FilteredGraphView: Forest, RootedForest where Base: RootedForest {}
extension InducedSubgraph: Forest where Base: Forest {}
extension InducedSubgraph: RootedForest where Base: RootedForest {}
extension UndirectedGraphView: Forest where Base: RootedForest {}
extension UndirectedGraphView: Tree where Base: RootedTree {}
extension CancellableGraphView: Forest where Base: Forest {}
extension CancellableGraphView: RootedForest where Base: RootedForest {}

// Reversal preserves the underlying links. Several children can become
// incoming neighbors, so it need not preserve unique parentage.
extension ReversedGraphView: Forest where Base: Forest & BidirectionalGraph {}
extension ReversedGraphView: Tree where Base: Tree & BidirectionalGraph {}

// MARK: - Acyclic graphs and trees

// These views retain every vertex and directed edge. Sorting outgoing edges
// can change the order of siblings without invalidating a topological order.
extension MemoizedGraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension MemoizedGraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base graph.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension MemoizedGraph: Forest where Base: Forest {}
extension MemoizedGraph: RootedForest where Base: RootedForest {}
extension MemoizedGraph: Tree where Base: Tree {}
extension MemoizedGraph: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension OrderedIncidences: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension OrderedIncidences: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base graph.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension OrderedIncidences: Forest where Base: Forest {}
extension OrderedIncidences: RootedForest where Base: RootedForest {}
extension OrderedIncidences: Tree where Base: Tree {}
extension OrderedIncidences: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension ComputedVertexPropertyGraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension ComputedVertexPropertyGraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base graph.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension ComputedVertexPropertyGraph: Forest where Base: Forest {}
extension ComputedVertexPropertyGraph: RootedForest where Base: RootedForest {}
extension ComputedVertexPropertyGraph: Tree where Base: Tree {}
extension ComputedVertexPropertyGraph: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension ComputedEdgePropertyGraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension ComputedEdgePropertyGraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base graph.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension ComputedEdgePropertyGraph: Forest where Base: Forest {}
extension ComputedEdgePropertyGraph: RootedForest where Base: RootedForest {}
extension ComputedEdgePropertyGraph: Tree where Base: Tree {}
extension ComputedEdgePropertyGraph: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension BipartiteGraphView: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension BipartiteGraphView: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The complete order supplied by the base graph.
    public var topologicalOrder: Base.TopologicalOrder { base.topologicalOrder }
}

extension BipartiteGraphView: Forest where Base: Forest {}
extension BipartiteGraphView: RootedForest where Base: RootedForest {}
extension BipartiteGraphView: Tree where Base: Tree {}
extension BipartiteGraphView: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension DAGView: Forest where Base: Forest {}
extension DAGView: RootedForest where Base: RootedForest {}
extension DAGView: Tree where Base: Tree {}
extension DAGView: RootedTree where Base: RootedTree {
    /// The root of the underlying tree.
    public var root: VertexDescriptor { base.root }
}

extension EdgeLookupGraph {
    @usableFromInline
    func filteredMatches(from source: VertexDescriptor, to destination: VertexDescriptor) -> [EdgeDescriptor]? {
        func scan<View: FilteredRowLookup>(_ view: View) -> [EdgeDescriptor]? {
            let lookup = view.lookupView.matchingEdges
            return (lookup as? (VertexDescriptor, VertexDescriptor) -> [EdgeDescriptor])?(source, destination)
        }
        guard let view = self as? any FilteredRowLookup else { return nil }
        return scan(view)
    }
}
