import OrderedCollections

// Stored rows and filters over them can always restart from the beginning.
// A collection result alone does not guarantee that the next call can reopen it.
@usableFromInline
protocol RepeatableOutgoingRows {}
extension InlineGraph: RepeatableOutgoingRows {}
extension IncidenceSnapshot: RepeatableOutgoingRows {}
extension IndexedRootedTree: RepeatableOutgoingRows {}
extension DAGView: RepeatableOutgoingRows where Base: RepeatableOutgoingRows {}
extension CancellableGraphView: RepeatableOutgoingRows where Base: RepeatableOutgoingRows {}
extension KeyedGraph: RepeatableOutgoingRows {}
extension FilteredGraphView: RepeatableOutgoingRows where Base: RepeatableOutgoingRows {}
extension IndexedEdgeStorage: RepeatableOutgoingRows {}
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

    @usableFromInline private(set) var selectionIncoming: SharedIncidenceRows<G.VertexDescriptor, G.EdgeDescriptor>.Read?
    @usableFromInline private(set) var listing: ((G.VertexDescriptor) -> LazyMapSequence<[G.EdgeDescriptor], G.EdgeDescriptor>)?

    @usableFromInline
    init(
        _ vertices: [G.VertexDescriptor],
        preservingSelection: Bool = false,
        projected: ((G.VertexDescriptor) -> AnyIterator<G.EdgeDescriptor>)? = nil
    ) where G.VertexDescriptor: Hashable {
        self.vertices = vertices
        typealias Prefix = IncidencePrefix<G.OutgoingEdges.Iterator>
        let cancellation = GraphCancellation(G.self)
        var rows: [G.VertexDescriptor: Prefix] = [:]
        @inline(__always) func cached(_ vertex: G.VertexDescriptor, _ make: @autoclosure () -> Prefix) -> Prefix {
            // Both the key lookup and opening the row can run client code.
            if let row = rows[vertex] { return row }
            guard !cancellation.hasRunOut else { return Prefix(values: []) }
            let row = make()
            if !cancellation.hasRunOut { rows[vertex] = row }
            return row
        }

        // Select the representation once. Lazy views need only their iterator.
        if let projected {
            prefix = { _, vertex in cached(vertex, Prefix(projected: projected(vertex))) }
        } else if preservingSelection, let read = selectionReader(for: G.self) {
            // A sort must drain the row anyway. Keep its original order for
            // edge enumeration without ever requesting an unreached row.
            var readers: [G.VertexDescriptor: IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>] = [:]
            func sorted(_ graph: G, _ vertex: G.VertexDescriptor) -> Prefix {
                let selection = read(graph, vertex)
                guard !cancellation.hasRunOut else { return Prefix(values: []) }
                guard let reader = selection else { return Prefix(edges: graph.outgoingEdges(of: vertex)) }
                let values = reader(false, cancellation)
                if !cancellation.hasRunOut { readers[vertex] = reader }
                return Prefix(values: values)
            }
            prefix = { graph, vertex in cached(vertex, sorted(graph, vertex)) }
            listing = { vertex in
                readers[vertex]?.listing?(cancellation) ?? (rows[vertex]?.values ?? []).lazy.map(unchangedIncidence)
            }
            selectionIncoming = SharedIncidenceRows.incomingSelection(for: G.self) { readers[$0] }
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

    // Inorder DFS needs both positions, including any vacant slot.
    @usableFromInline typealias Positions = (G, G.VertexDescriptor) -> (left: G.EdgeDescriptor?, right: G.EdgeDescriptor?)
    private var savedPositions: Positions?

    @usableFromInline
    func sharingPositions(_ read: @escaping Positions) -> Positions where G.VertexDescriptor: Hashable {
        if let savedPositions { return savedPositions }
        var pairs: [G.VertexDescriptor: (G.EdgeDescriptor?, G.EdgeDescriptor?)] = [:]
        let positions: Positions = { graph, vertex in
            if let pair = pairs[vertex] { return pair }
            guard !graph.hasRunOut else { return (nil, nil) }
            let pair = read(graph, vertex)
            if !graph.hasRunOut { pairs[vertex] = pair }
            return pair
        }
        savedPositions = positions
        return positions
    }

    // Only shared directions need an incoming row for tied predecessors.
    @usableFromInline private(set) var incoming: ((G.VertexDescriptor, [G.EdgeDescriptor]) -> [G.EdgeDescriptor])?
}

// Filtering preserves an existing edge listing. A new induced subgraph
// defines its own listing instead, even when it uses a filter internally.
private protocol ListingFilter: IncidenceGraph, FilterInput where FilterBase: SelectedRowListing {}
extension FilteredGraphView: ListingFilter where Base: SelectedRowListing {}
extension SelectedEdges: ListingFilter where Base: SelectedRowListing {}
extension DAGView: ListingFilter where Base: ListingFilter {}
extension BipartiteGraphView: ListingFilter where Base: ListingFilter {}
extension CancellableGraphView: ListingFilter where Base: ListingFilter {}
extension ComputedEdgePropertyGraph: ListingFilter where Base: ListingFilter {}
extension ComputedVertexPropertyGraph: ListingFilter where Base: ListingFilter {}

// A saved view may already own the only copy of the original listing.
// Sorting and caching affect traversal without changing that listing.
private protocol SavedListing: Graph {
    typealias Read = (VertexDescriptor) -> [EdgeDescriptor]
    func savedListing(sorted: Bool) -> Read?
}

private func originalRows<G: Graph>(in graph: G, sorted: Bool) -> ((G.VertexDescriptor) -> [G.EdgeDescriptor])? {
    typealias Read = (G.VertexDescriptor) -> [G.EdgeDescriptor]
    func open<S: SavedListing>(_ source: S) -> Read? {
        guard let read = source.savedListing(sorted: sorted) else { return nil }
        return (read as Any) as? Read
    }
    guard let source = graph as? any SavedListing else { return nil }
    return open(source)
}

extension FilteredGraphView: SavedListing {
    fileprivate func savedListing(sorted: Bool) -> Read? {
        guard let selection = inputs?.selection else { return originalRows(in: base, sorted: sorted) }
        return sorted || inputs?.listing != nil ? selection.row : nil
    }
}

extension SavedListing where Self: ForwardingFilterInputs, Base: SavedListing {
    fileprivate func savedListing(sorted: Bool) -> Read? { base.savedListing(sorted: sorted) }
}
extension ComputedEdgePropertyGraph: SavedListing where Base: SavedListing {}
extension ComputedVertexPropertyGraph: SavedListing where Base: SavedListing {}
extension BipartiteGraphView: SavedListing where Base: SavedListing {}
extension DAGView: SavedListing where Base: SavedListing {}

extension OrderedIncidences: SavedListing where Base: SavedListing {
    fileprivate func savedListing(sorted: Bool) -> Read? { base.savedListing(sorted: true) }
}
extension MemoizedGraph: SavedListing where Base: SavedListing {
    fileprivate func savedListing(sorted: Bool) -> Read? { base.savedListing(sorted: sorted) }
}
extension CancellableGraphView: SavedListing where Base: SavedListing {
    fileprivate func savedListing(sorted: Bool) -> Read? { base.savedListing(sorted: sorted) }
}

extension SearchRows where G.VertexDescriptor: Hashable {
    @usableFromInline
    static func saving(_ graph: G) -> SearchRows<G> {
        func filtered<F: ListingFilter>(_ filter: F) -> SearchRows<G>? {
            var view = filter.lookupView
            guard view.inputs?.row == nil, view.inputs?.paired == nil, view.inputs?.prefix == nil,
                let order = view.base.orderedSelection()
            else { return nil }

            // Only the input to the predicate needs sorting. A discovery
            // limit can stop the filter before the end of that sorted row.
            let policy = GraphCancellation(F.self)
            view.inputs = .init()
            view.inputs?.row = { order.outgoing($0, policy) }
            let rows = SearchRows<F>([], projected: { AnyIterator(view.outgoingEdges(of: $0).makeIterator()) })
            // The predecessor view selects its winners by descriptor, so
            // neither original order needs to run the predicate again.
            rows.listing = { order.listing($0, policy) }
            if let read = order.incoming {
                rows.incoming = { vertex, _ in policy.collected(read(vertex, policy)) }
            }
            return rows as? SearchRows<G>
        }
        let rows: SearchRows<G>
        if let source = graph as? any ListingFilter, let selected = filtered(source) {
            rows = selected
        } else if let paired = PairedSearchInput(graph) {
            rows = SearchRows([], projected: paired.outgoing)
            rows.incoming = paired.incoming
            rows.listing = paired.listing
        } else {
            rows = SearchRows([], preservingSelection: true)
        }
        if let input = rows.selectionIncoming {
            let policy = GraphCancellation(G.self)
            rows.incoming = { vertex, _ in policy.collected(input(vertex, policy)) }
        }
        if let read = originalRows(in: graph, sorted: false) {
            rows.listing = { read($0).lazy.map(unchangedIncidence) }
        }
        return rows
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

// A collection can be traversed repeatedly, but a second call to vertices()
// need not return the same collection. Rely only on known repeatable graphs.
@usableFromInline
protocol RepeatableVertexListing {}
extension InlineGraph: RepeatableVertexListing {}
extension KeyedGraph: RepeatableVertexListing {}
extension IncidenceSnapshot: RepeatableVertexListing {}
extension AdjacencyMatrix: RepeatableVertexListing {}
extension StorageBackedAdjacencyList: RepeatableVertexListing where VertexStore == OrderedVertexStorage {}
extension CancellableGraphView: RepeatableVertexListing where Base: RepeatableVertexListing {}
#if !GRAPHS_USES_TRAITS || GRAPHS_GRID_GRAPH
    extension GridGraph: RepeatableVertexListing {}
#endif

extension VertexListGraph where VertexDescriptor: Hashable {
    // Capture the exact input, including duplicates, as the search initializes
    // its labels. Do not pull ahead of an observer or a cancelling key lookup.
    @inlinable
    func recordPathListing(_ visit: (VertexDescriptor) -> Void) -> [VertexDescriptor]? {
        let cancellation = GraphCancellation(Self.self)
        if Self.self is any RepeatableVertexListing.Type {
            cancellation.forEach(vertices(), visit)
            return nil
        }
        var listing: [VertexDescriptor] = []
        cancellation.forEach(vertices()) { vertex in
            listing.append(vertex)
            visit(vertex)
        }
        return listing
    }

    #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
        // Reuse the index's array unless a duplicate makes the original listing
        // different. A tree must reject duplicates only when they are reachable.
        @inlinable
        func allPairsIndex() -> (DescriptorIndex<VertexDescriptor>, [VertexDescriptor]?) {
            if Self.self is any RepeatableVertexListing.Type { return (vertexIndex(), nil) }
            var keys: OrderedSet<VertexDescriptor> = []
            var listing: [VertexDescriptor]?
            GraphCancellation(Self.self).forEach(vertices()) { vertex in
                if !keys.append(vertex).inserted, listing == nil { listing = keys.elements }
                listing?.append(vertex)
            }
            return (DescriptorIndex(descriptors: UniqueElements(keys)), listing ?? keys.elements)
        }
    #endif

    @inlinable
    func initialPathDistances<Weight>(
        sharing listing: [VertexDescriptor]?,
        as type: Weight.Type
    )
        -> ([VertexDescriptor: Cost<Weight>], [VertexDescriptor]?)
    {
        if listing != nil || Self.self is any RepeatableVertexListing.Type {
            return (infiniteDistances(listing: listing, as: type), listing)
        }
        var distances: [VertexDescriptor: Cost<Weight>] = [:]
        let order = recordPathListing { distances[$0] = .infinite }
        return (distances, order)
    }

    @inlinable
    func infiniteDistances<Weight>(listing: [VertexDescriptor]?, as _: Weight.Type) -> [VertexDescriptor: Cost<Weight>] {
        guard let listing else {
            return Dictionary(vertices().lazy.map { ($0, Cost<Weight>.infinite) }, uniquingKeysWith: { first, _ in first })
        }
        guard !listing.isEmpty else { return [:] }
        // Keep the shared array concrete. Passing it through a generic sequence
        // can allocate for every vertex in every saved row.
        var distances = [VertexDescriptor: Cost<Weight>](minimumCapacity: listing.count)
        // A buffered listing no longer goes through the graph's cancellable iterator.
        GraphCancellation(Self.self).forEach(listing) { distances[$0] = .infinite }
        return distances
    }
}

protocol ReplayingSearch: StreamingRowStrategy {
    associatedtype Input: IncidenceGraph where Input.VertexDescriptor: Hashable
    var rows: SearchRows<Input>? { get set }
}

protocol ReplayingRowStrategy: RowListingStrategy, ReplayingSearch where RowVertex == Input.VertexDescriptor {}

extension ReplayingRowStrategy {
    func sharingListing(_ vertices: [Input.VertexDescriptor]) -> Self {
        var copy = self
        copy.rows = SearchRows(vertices)
        return copy
    }
}

extension ReplayingSearch {
    func sharingIncidences() -> Self {
        var copy = self
        // Sparse searches need no vertex listing.
        copy.rows = SearchRows([])
        return copy
    }
}
