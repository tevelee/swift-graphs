// Stored rows and filters over them can always restart from the beginning.
// A collection result alone does not guarantee that the next call can reopen it.
@usableFromInline
protocol RepeatableOutgoingRows {}
extension InlineGraph: RepeatableOutgoingRows {}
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

    init(_ vertices: [G.VertexDescriptor]) where G.VertexDescriptor: Hashable {
        self.vertices = vertices
        var rows: [G.VertexDescriptor: IncidencePrefix<G.OutgoingEdges.Iterator>] = [:]
        prefix = { graph, vertex in
            if let row = rows[vertex] { return row }
            let row = IncidencePrefix(graph.outgoingEdges(of: vertex).makeIterator())
            rows[vertex] = row
            return row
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
        if let listing { return Dictionary(uniqueKeysWithValues: listing.lazy.map { ($0, Cost<Weight>.infinite) }) }
        return Dictionary(uniqueKeysWithValues: vertices().lazy.map { ($0, Cost<Weight>.infinite) })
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
