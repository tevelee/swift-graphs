import OrderedCollections

/// A finite selection of vertices and all edges between them.
///
/// Create a view with `graph.induced(by: vertices)`. The first occurrence of
/// each vertex determines its position. Isolated vertices stay in the view.
/// Vertex and edge descriptors refer to the same objects as in the base.
/// Keep the base topology and any filter predicates stable during use.
///
/// Even when the base generates edges on demand, the selection supplies a
/// vertex list and a way to enumerate every internal edge. See <doc:Subgraphs>.
public struct InducedSubgraph<Base: IncidenceGraph>: IncidenceGraph, VertexListGraph, EdgeLookupGraph
where Base.VertexDescriptor: Hashable {
    /// The original vertex descriptor.
    public typealias VertexDescriptor = Base.VertexDescriptor
    /// The original edge descriptor.
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    /// The graph on which the selection was made. Resolve crossing edges here.
    public let base: Base
    @usableFromInline let selected: OrderedSet<VertexDescriptor>
    @usableFromInline let selection = EndpointSelection<Base>()
    @usableFromInline var rowCancellation = GraphCancellation(Base.self)

    @inlinable
    internal init(base: Base, selected: OrderedSet<VertexDescriptor>) {
        self.base = base
        self.selected = selected
    }

    @inlinable var view: FilteredGraphView<Base> {
        var filter = base.filterVertices(where: selected.contains)
        filter.cancellation = rowCancellation
        return filter
    }

    /// Whether a vertex belongs to the selection, in expected O(1) time.
    @inlinable
    public func contains(vertex: VertexDescriptor) -> Bool { indexedValue(selected.contains(vertex), or: false) }

    /// The distinct selected vertices in first-occurrence order.
    @inlinable
    public func vertices() -> [VertexDescriptor] { hasRunOut ? [] : selected.elements }

    /// The number of selected vertices, including isolates.
    @inlinable public var vertexCount: Int { hasRunOut ? 0 : selected.count }

    /// The outgoing incidences whose destinations also belong to the selection.
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> FilteredGraphView<Base>.OutgoingEdges {
        view.outgoingEdges(of: vertex)
    }

    /// Counts retained outgoing incidences by scanning the base row.
    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int { view.outDegree(of: vertex) }

    @inlinable
    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        guard !rowCancellation.hasRunOut else { return nil }
        return selection.resolve(edge, in: base) { vertex in
            rowCancellation.checkedRead(selected.contains(vertex)) == true
        }
    }

    /// The source of a retained edge, or nil if either endpoint is outside.
    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { visibleEndpoints(of: edge)?.source }

    /// The destination of a retained edge, or nil if either endpoint is outside.
    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { visibleEndpoints(of: edge)?.destination }

    /// Returns the first retained edge from the source to the destination.
    @inlinable
    public func edge(from source: VertexDescriptor, to destination: VertexDescriptor) -> EdgeDescriptor? {
        view.edge(from: source, to: destination)
    }

    /// The outgoing cut, in selection order and then base row order.
    ///
    /// Each returned incidence starts inside the selection and ends outside it.
    /// On a symmetric undirected graph each crossing edge appears once.
    /// Use `base.destination(of:)` to read the outside endpoint.
    @inlinable
    public func edgesLeaving() -> some Sequence<EdgeDescriptor> {
        cut(rows: base.outgoingEdges, endpoint: base.destination)
    }

    // The selection and a buffered row can both outlive the base iterator's
    // cancellation checks. Stop before asking either for another element.
    @inlinable
    func cut<Row: Sequence<EdgeDescriptor>>(
        rows: @escaping (VertexDescriptor) -> Row,
        endpoint: @escaping (EdgeDescriptor) -> VertexDescriptor?
    ) -> some Sequence<EdgeDescriptor> {
        let cancellation = GraphCancellation(Base.self)
        return sequence(state: (vertices: vertices().makeIterator(), row: Optional<Row.Iterator>.none)) { state in
            while !cancellation.hasRunOut {
                if let edge = state.row?.next() {
                    guard !cancellation.hasRunOut else { return nil }
                    guard let other = endpoint(edge) else { continue }
                    // An interrupted membership check cannot establish a crossing.
                    guard let inside = cancellation.checkedRead(selected.contains(other)) else { return nil }
                    if !inside { return edge }
                } else {
                    guard !cancellation.hasRunOut, let vertex = state.vertices.next() else { return nil }
                    let edges = rows(vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    state.row = edges.makeIterator()
                }
            }
            return nil
        }
    }
}

// These listings contain distinct vertices and can answer membership queries
// without scanning the listing. A filtered view may instead hold a replay.
@usableFromInline
protocol IndexedVertexListing {}

extension UniqueElements: IndexedVertexListing {}
extension Range: IndexedVertexListing where Bound == Int {}
extension FilteredGraphView.Vertices: IndexedVertexListing where Base.Vertices: IndexedVertexListing {}
extension CancellableGraphView.Elements: IndexedVertexListing where Source: IndexedVertexListing {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph.Vertices: IndexedVertexListing {}
#endif

@usableFromInline
func indexedIntersection<Listing: Sequence, Vertex: Hashable>(
    _ listing: Listing,
    with candidates: OrderedSet<Vertex>,
    cancellation: GraphCancellation
) -> OrderedSet<Vertex>? {
    guard listing is any IndexedVertexListing || listing is Set<Vertex> else { return nil }
    var kept: OrderedSet<Vertex> = []
    for vertex in candidates {
        guard !cancellation.hasRunOut else { return [] }
        guard let candidate = vertex as? Listing.Element, let present = listing._customContainsEquatableElement(candidate) else { return nil }
        if present, !cancellation.hasRunOut { kept.append(vertex) }
    }
    return kept
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Selects distinct vertices in first-occurrence order and all internal edges.
    ///
    /// A finite vertex list, when available, excludes descriptors absent from
    /// this graph. For a graph without a list, supply only valid descriptors.
    /// The input is consumed once. No incidence rows are needed for construction.
    ///
    /// - Complexity: For k inputs, expected O(k) time and space plus one membership
    ///   lookup per distinct candidate on indexed listings. Other listings need at
    ///   most one pass, stopping once all candidates are found.
    @inlinable
    public func induced(by vertices: some Sequence<VertexDescriptor>) -> InducedSubgraph<Self> {
        let cancellation = GraphCancellation(Self.self)
        var selected = cancellation.enabled ? OrderedSet(cancellation.elements(vertices)) : UniqueElements(vertices).orderedSet
        if !selected.isEmpty, !cancellation.hasRunOut, let listed = self as? any VertexListGraph {
            // Open the existential so generic incidence-only callers also
            // respect an existing selection on the immediate base.
            func intersect<G: VertexListGraph>(_ graph: G) {
                let listing = graph.vertices()
                guard !cancellation.hasRunOut else { return }
                if let kept = indexedIntersection(listing, with: selected, cancellation: cancellation) {
                    selected = kept
                    return
                }
                // Mark positions in the caller's order. Repeated vertices in
                // the listing count once, and a complete match needs no rebuild.
                var present = Array(repeating: false, count: selected.count)
                var remaining = selected.count
                for vertex in listing {
                    guard !cancellation.hasRunOut else { return }
                    if let descriptor = vertex as? VertexDescriptor, let index = selected.firstIndex(of: descriptor), !present[index] {
                        present[index] = true
                        remaining -= 1
                        if remaining == 0 { return }
                    }
                    guard !cancellation.hasRunOut else { return }
                }
                guard !cancellation.hasRunOut else { return }
                var kept = OrderedSet<VertexDescriptor>(minimumCapacity: selected.count - remaining)
                for index in selected.indices where present[index] {
                    kept.append(selected[index])
                    guard !cancellation.hasRunOut else { return }
                }
                selected = kept
            }
            intersect(listed)
        }
        return InducedSubgraph(base: self, selected: cancellation.hasRunOut ? [] : selected)
    }
}

extension InducedSubgraph: BidirectionalGraph where Base: BidirectionalGraph {
    /// The incoming incidences whose sources also belong to the selection.
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        view.incomingEdges(of: vertex)
    }

    /// Counts retained incoming incidences by scanning the base row.
    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { view.inDegree(of: vertex) }

    /// The incoming cut, in selection order and then base row order.
    ///
    /// Each returned incidence starts outside the selection and ends inside.
    /// Use `base.source(of:)` to read the outside endpoint.
    @inlinable
    public func edgesEntering() -> some Sequence<EdgeDescriptor> {
        cut(rows: base.incomingEdges, endpoint: base.source)
    }
}

// A directed selection streams every edge. For undirected bases we either
// know that pairs survive or must decide from the selected rows themselves.
private enum InducedEdgeScan<Edge> {
    case paired((Edge) -> Bool)
    case projected([Edge])
}

private protocol InducedIncidences: Sequence {
    func edgeScan() -> InducedEdgeScan<Element>
}

extension InducedSubgraph: EdgeListGraph {
    /// A fresh scan of the selected rows, retaining each symmetric edge once.
    public struct Edges: Sequence {
        @usableFromInline let vertices: [VertexDescriptor]
        @usableFromInline var view: FilteredGraphView<Base>

        @inlinable
        init(vertices: [VertexDescriptor], view: FilteredGraphView<Base>) {
            self.vertices = vertices
            self.view = view
        }

        /// Starts an independent scan in selected vertex order.
        @inlinable
        public func makeIterator() -> Iterator { Iterator(self) }

        /// Visits internal edges in selected vertex order.
        public struct Iterator: IteratorProtocol {
            @usableFromInline let view: FilteredGraphView<Base>
            @usableFromInline var vertices: IndexingIterator<[VertexDescriptor]>
            @usableFromInline var row: FilteredGraphView<Base>.OutgoingEdges.Iterator?
            @usableFromInline let accept: ((EdgeDescriptor) -> Bool)?
            @usableFromInline var projected: IndexingIterator<[EdgeDescriptor]>?
            @usableFromInline var finished = false
            @usableFromInline let cancellation: GraphCancellation

            // Not inlinable: preparing an undirected scan reads internal protocols.
            @usableFromInline
            init(_ edges: Edges) {
                view = edges.view
                cancellation = view.cancellation
                vertices = edges.vertices.makeIterator()
                func prepare<G: InducedIncidences>(_ selection: G) -> InducedEdgeScan<EdgeDescriptor>? {
                    selection.edgeScan() as? InducedEdgeScan<EdgeDescriptor>
                }
                let scan: InducedEdgeScan<EdgeDescriptor>?
                if !cancellation.hasRunOut, let paired = edges as? any InducedIncidences {
                    scan = prepare(paired)
                } else {
                    scan = nil
                }
                // A different task can advance the iterator after an interrupted scan.
                switch cancellation.hasRunOut ? .projected([]) : scan {
                    case .paired(let first):
                        accept = first
                    case .projected(let edges):
                        accept = nil
                        projected = edges.makeIterator()
                    case nil:
                        accept = nil
                }
            }

            /// Returns the next visible edge in base incidence order.
            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                guard !finished else { return nil }
                let edge = advance()
                if edge == nil { finished = true }
                return edge
            }

            @inlinable
            mutating func advance() -> EdgeDescriptor? {
                if projected != nil { return cancellation.hasRunOut ? nil : projected?.next() }
                while !cancellation.hasRunOut {
                    if let edge = row?.next() {
                        if accept?(edge) ?? true { return cancellation.hasRunOut ? nil : edge }
                    } else {
                        guard !cancellation.hasRunOut, let vertex = vertices.next() else { return nil }
                        row = view.outgoingEdges(of: vertex).makeIterator()
                    }
                }
                return nil
            }
        }
    }

    /// Scans selected rows in vertex order. The first incidence represents
    /// each undirected edge, including a loop. Directed edges keep multiplicity.
    /// When a filter can split pairs, the iterator buffers the internal incidences
    /// to decide whether every pair survives without reopening any selected row.
    /// Use a memoized base for separate passes over single-pass rows.
    @inlinable
    public func edges() -> Edges { Edges(vertices: vertices(), view: view) }

    /// Counts internal edges by scanning the selected incidence rows.
    @inlinable public var edgeCount: Int { rowCancellation.readCount(edges().count) ?? 0 }
}

extension InducedSubgraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the original edge identity in both orientations.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether every internal edge retains both incidences. Restriction can
    /// remove all single incidences of an asymmetric base, restoring symmetry.
    public var exposesBothIncidences: Bool {
        guard !hasRunOut else { return false }
        if base.prepareIncidencePairs() { return !hasRunOut }
        return hasCompletePairs(in: edges().visitSelectedRows)
    }

}

extension InducedSubgraph.Edges: InducedIncidences where Base: UndirectedIncidenceGraph {
    fileprivate func visitSelectedRows(_ visit: (Base.EdgeDescriptor) -> Void) -> Bool {
        let cancellation = view.cancellation
        for vertex in vertices {
            guard !cancellation.hasRunOut else { return false }
            for edge in view.outgoingEdges(of: vertex) { visit(edge) }
        }
        return !cancellation.hasRunOut
    }

    fileprivate func edgeScan() -> InducedEdgeScan<Base.EdgeDescriptor> {
        if view.base.prepareIncidencePairs() {
            var pairs = IncidencePairs<Base.EdgeDescriptor, Base.EdgeIdentity>()
            return .paired { pairs.insert($0, identity: view.base.edgeIdentity(of: $0)) }
        }
        return .projected(view.base.projectEdges(in: visitSelectedRows))
    }
}

extension InducedSubgraph: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension InducedSubgraph: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension InducedSubgraph: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension InducedSubgraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge payload.
    @inlinable
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}

extension InducedSubgraph: BipartiteGraph where Base: BipartiteGraph {
    /// Lists selected left vertices in selection order, including isolates.
    @inlinable
    public func leftPartition() -> LazyFilterSequence<[VertexDescriptor]> {
        vertices().lazy.filter { base.partition(of: $0) == .left }
    }

    /// Lists selected right vertices in selection order, including isolates.
    @inlinable
    public func rightPartition() -> LazyFilterSequence<[VertexDescriptor]> {
        vertices().lazy.filter { base.partition(of: $0) == .right }
    }

    /// The original partition of a selected vertex, or nil if it is absent.
    @inlinable
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        indexedValue(selected.contains(vertex), or: false) ? base.partition(of: vertex) : nil
    }
}

extension InducedSubgraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension InducedSubgraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The base order restricted to selected vertices. This may differ from
    /// the order returned by `vertices()`.
    @inlinable public var topologicalOrder: LazyFilterSequence<Base.TopologicalOrder> { view.topologicalOrder }
}

extension InducedSubgraph: TaskCancellableGraph, TaskCancellationView where Base: TaskCancellableGraph {}
extension InducedSubgraph: Sendable where Base: Sendable, VertexDescriptor: Sendable {}

extension InducedSubgraph: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// Reads both positions together, leaving excluded positions empty.
    @inlinable
    public func binaryEdges(of vertex: VertexDescriptor) -> (left: EdgeDescriptor?, right: EdgeDescriptor?) {
        view.binaryEdges(of: vertex)
    }

    /// The retained left edge, if present.
    @inlinable
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.leftEdge(of: vertex) }

    /// The retained right edge, if present.
    @inlinable
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.rightEdge(of: vertex) }
}

extension InducedSubgraph: PairedIncidenceSource where Base: PairedIncidenceSource {
    // Restricting both endpoints keeps the order of the surviving pairs.
    static var canFlipSavedRows: Bool { Base.self is any ReversibleIncidenceRows.Type }

    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        if base.filtersOnlyEdges { return base.filterVertices(where: selected.contains).reader(at: vertex, needsLookup: needsLookup) }
        return view.reader(at: vertex, needsLookup: needsLookup)
    }

    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        if base.filtersOnlyEdges { return base.filterVertices(where: selected.contains).sharedRows() }
        return view.sharedRows()
    }
}

extension InducedSubgraph: FilteredRowLookup, FilterInput, FilterLookup, RowLookup {
    var lookupView: FilteredGraphView<Base> { view }
}

extension InducedSubgraph {
    @inlinable
    func edges(reading inputs: FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>) -> Edges {
        var listing = edges()
        // The supplied rows have already passed the selection's endpoint checks.
        listing.view.remainingVertexRule = nil
        listing.view.inputs = inputs
        return listing
    }
}
