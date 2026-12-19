// Stored rows and filters over them can always restart from the beginning.
// A collection result alone does not guarantee that the next call can reopen it.
@usableFromInline
protocol RepeatableOutgoingRows {}
extension InlineGraph: RepeatableOutgoingRows {}
extension IncidenceSnapshot: RepeatableOutgoingRows {}
extension IndexedRootedTree: RepeatableOutgoingRows {}
extension DAGView: RepeatableOutgoingRows where Base: RepeatableOutgoingRows {}
extension KeyedGraph: RepeatableOutgoingRows {}
extension FilteredGraphView: RepeatableOutgoingRows where Base: RepeatableOutgoingRows {}
extension CacheInOutEdges: RepeatableOutgoingRows {}
extension StorageBackedAdjacencyList: RepeatableOutgoingRows where EdgeStore: RepeatableOutgoingRows {}

#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph: RepeatableOutgoingRows {}
#endif

// Each iterator has its own input. Share only the incidence sequences, so
// costs, policies, work limits and observations still belong to each search.
@usableFromInline
final class SearchRows<G: IncidenceGraph> {
    @inlinable static var needsReplay: Bool { !(G.self is any RepeatableOutgoingRows.Type) }
    @usableFromInline let vertices: [G.VertexDescriptor]
    @usableFromInline let prefix: (G, G.VertexDescriptor) -> IncidencePrefix<G.OutgoingEdges.Iterator>

    private(set) var listing: ((G.VertexDescriptor) -> LazyMapSequence<[G.EdgeDescriptor], G.EdgeDescriptor>)?

    init(_ vertices: [G.VertexDescriptor], preservingSelection: Bool = false) where G.VertexDescriptor: Hashable {
        self.vertices = vertices
        typealias Prefix = IncidencePrefix<G.OutgoingEdges.Iterator>
        var rows: [G.VertexDescriptor: Prefix] = [:]
        @inline(__always) func cached(_ vertex: G.VertexDescriptor, _ make: @autoclosure () -> Prefix) -> Prefix {
            if let row = rows[vertex] { return row }
            let row = make()
            rows[vertex] = row
            return row
        }

        // Select the representation once. Lazy views need only their iterator.
        if preservingSelection, let read = selectionReader(for: G.self) {
            // A sort must drain the row anyway. Keep its original order for
            // edge enumeration without ever requesting an unreached row.
            let cancellation = GraphCancellation(G.self)
            var readers: [G.VertexDescriptor: IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>] = [:]
            func sorted(_ graph: G, _ vertex: G.VertexDescriptor) -> Prefix {
                guard let reader = read(graph, vertex) else { return Prefix(edges: graph.outgoingEdges(of: vertex)) }
                readers[vertex] = reader
                return Prefix(values: reader(false, cancellation))
            }
            prefix = { graph, vertex in cached(vertex, sorted(graph, vertex)) }
            listing = { vertex in
                readers[vertex]?.listing?(cancellation) ?? (rows[vertex]?.values ?? []).lazy.map(unchangedIncidence)
            }
        } else if G.OutgoingEdges.self == [G.EdgeDescriptor].self {
            prefix = { graph, vertex in cached(vertex, Prefix(edges: graph.outgoingEdges(of: vertex))) }
        } else {
            prefix = { graph, vertex in cached(vertex, Prefix(graph.outgoingEdges(of: vertex).makeIterator())) }
        }
    }

    // A discovery limit can stop mid-row. Replay the prefix first and pull
    // from the original iterator only when a later search reaches its end.
    @usableFromInline
    struct Edges: Sequence, IteratorProtocol {
        @usableFromInline let row: IncidencePrefix<G.OutgoingEdges.Iterator>?
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline var index = 0

        @inlinable init(_ row: IncidencePrefix<G.OutgoingEdges.Iterator>?, cancellation: GraphCancellation) {
            self.row = row
            self.cancellation = cancellation
        }

        @inlinable mutating func next() -> G.EdgeDescriptor? {
            guard !cancellation.hasRunOut, let edge = row?.element(at: index), !cancellation.hasRunOut else { return nil }
            index += 1
            return edge
        }
    }

    @inlinable
    func edges(of vertex: G.VertexDescriptor, in graph: G, cancellation: GraphCancellation) -> Edges {
        Edges(cancellation.hasRunOut ? nil : prefix(graph, vertex), cancellation: cancellation)
    }

    init(paired: PairedSearchInput<G.VertexDescriptor, G.EdgeDescriptor>) where G.VertexDescriptor: Hashable {
        vertices = []
        typealias Prefix = IncidencePrefix<G.OutgoingEdges.Iterator>
        var rows: [G.VertexDescriptor: Prefix] = [:]
        prefix = { _, vertex in
            if let row = rows[vertex] { return row }
            let row = Prefix(projected: paired.outgoing(vertex))
            rows[vertex] = row
            return row
        }
        // A split pair needs both orientations before projection. Going
        // through the base edge list can open the same selected rows again.
        listing = paired.listing ?? { (rows[$0]?.values ?? []).lazy.map(unchangedIncidence) }
    }
}

extension SearchRows where G.VertexDescriptor: Hashable {
    // A vertex can be expanded under several labels in the same iterator.
    // Retain the input only when the graph cannot promise a fresh row.
    @usableFromInline
    static func forReopening() -> SearchRows? {
        needsReplay ? SearchRows([]) : nil
    }
}

extension VertexListGraph where VertexDescriptor: Hashable {
    @inlinable
    func infiniteDistances<Weight>(listing: [VertexDescriptor]?, as _: Weight.Type) -> [VertexDescriptor: Cost<Weight>] {
        func initialize<S: Sequence>(_ vertices: S) -> [VertexDescriptor: Cost<Weight>] where S.Element == VertexDescriptor {
            Dictionary(vertices.lazy.map { ($0, Cost<Weight>.infinite) }, uniquingKeysWith: { first, _ in first })
        }
        if let listing { return initialize(listing) }
        return initialize(vertices())
    }
}

protocol ReplayingRowStrategy: RowListingStrategy, StreamingRowStrategy {
    associatedtype Input: IncidenceGraph where Input.VertexDescriptor == RowVertex, RowVertex: Hashable
    var rows: SearchRows<Input>? { get set }
}

extension ReplayingRowStrategy {
    func sharingListing(_ vertices: [Input.VertexDescriptor]) -> Self {
        var copy = self
        copy.rows = SearchRows(vertices)
        return copy
    }

    func sharingIncidences() -> Self {
        var copy = self
        // No unreachable labels until all sources have been seen.
        copy.rows = SearchRows([])
        return copy
    }
}
