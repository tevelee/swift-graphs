// Resolve selection forwarding once per cache. The function takes the
// current graph and vertex, so it captures neither a row nor a cache.
private func readSelection<G: SelectedRowListing>(
    _ graph: G,
    _ vertex: G.VertexDescriptor
) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>? {
    graph.selectedReader(at: vertex)
}

@usableFromInline
typealias SelectionReader<G: IncidenceGraph> = (G, G.VertexDescriptor) -> IncidenceReader<G.VertexDescriptor, G.EdgeDescriptor>?
where G.VertexDescriptor: Hashable

@usableFromInline
func selectionReader<G: IncidenceGraph>(for type: G.Type) -> SelectionReader<G>? where G.VertexDescriptor: Hashable {
    func open<S: SelectedRowListing>(_ source: S.Type) -> SelectionReader<G>? {
        let read: SelectionReader<S> = readSelection
        // Swift 6.0 and 6.1 diagnose a direct cast between the two
        // generic function types even when the opened type is G.
        return (read as Any) as? SelectionReader<G>
    }
    guard let source = type as? any SelectedRowListing.Type, source.hasSeparateListing else { return nil }
    return open(source)
}

extension MemoizedGraph: ForwardingSelectedRows, SelectedRowListing where Base: SelectedRowListing {
    func selectedReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        if cache.capacity == 0 { return base.selectedReader(at: vertex) }
        guard cache.keepsListing else { return nil }
        // An outer cache must warm this cache too. Share the cursor before
        // sorting so invalidation during a callback still drops the entry.
        let revision = cache.revision
        let pending = cache.pending
        let reader = pending[vertex] ?? base.selectedReader(at: vertex)
        cache.retainInput(reader, at: vertex, revision: revision)
        return reader
    }

    func orderedSelection() -> SelectionOrder<VertexDescriptor, EdgeDescriptor>? {
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        let original = base.orderedSelection()
        // Paired readers already snapshot both directions unless a sort
        // introduced a third order for edge enumeration.
        if original == nil, base is any PairedIncidenceSource { return nil }
        // An early cache miss may evict a later hit before enumeration reaches it.
        let outgoing = cache.outgoing
        let readers = cache.pending
        guard !outgoing.isEmpty || !readers.isEmpty else { return original }
        let read = Rows.memoizing { vertex, policy in
            if let row = outgoing[vertex] { return row.edges }
            // Lookup can leave just a prefix, even when traversal and
            // listing use the same order. Finish it before consulting the live cache.
            if let reader = readers[vertex] { return reader(false, policy) }
            if let original { return policy.collected(original.outgoing(vertex, policy)) }
            return policy.collected(outgoingEdges(of: vertex))
        }
        guard cache.keepsListing, let original else { return .init(listing: read, outgoing: read, incoming: nil) }
        let listing: Rows.Read = { vertex, policy in
            readers[vertex]?.listing?(policy) ?? original.listing(vertex, policy)
        }
        let incoming: Rows.Read? = original.incoming.map { fallback in
            { vertex, policy in
                guard let reader = readers[vertex] else { return fallback(vertex, policy) }
                return reader(true, policy).lazy.map(unchangedIncidence)
            }
        }
        return .init(listing: listing, outgoing: read, incoming: incoming)
    }
}

extension IncidenceGraph where Self: EdgeListGraph & VertexListGraph, VertexDescriptor: Hashable {
    // When listing edges reads outgoing rows, a later traversal must use
    // those same rows. Independent edge lists need no extra storage.
    @usableFromInline
    var selectionForTraversal: MemoizedGraph<Self>? {
        self is any SelectedRowListing ? memoized() : nil
    }
}

extension MemoizedGraph {
    // Listing a sorted selection must not run a comparator. Its reader also
    // supplies the original, unsorted incidences for the symmetry check.
    private func listingRow(at vertex: VertexDescriptor) -> LazyMapSequence<[EdgeDescriptor], EdgeDescriptor> {
        if let read = cache.readSelection {
            let revision = cache.revision
            let pending = cache.pending
            let reader = pending[vertex] ?? read(base, vertex)
            cache.retainInput(reader, at: vertex, revision: revision)
            if let listing = reader?.listing { return listing(rowCancellation) }
        }
        return outgoingEdges(of: vertex).lazy.map(unchangedIncidence)
    }

    @usableFromInline
    func selectedEdges(in graph: Base) -> Base.Edges? where Base: EdgeListGraph {
        guard cache.capacity != 0, graph is any SelectedRowListing else { return nil }
        return graph.selectedEdges(using: listingInputs())
    }

    // A directed confirmation can stop halfway through the last listed row.
    // Reuse the listing cursor unless traversal has a different order.
    @usableFromInline
    var traversalAfterListing: FilteredGraphView<Base> {
        var traversal = base.filterVertices { _ in true }
        traversal.remainingVertexRule = nil
        traversal.inputs = listingInputs(forTraversal: true)
        return traversal
    }

    private func listingInputs(forTraversal: Bool = false) -> FilteredGraphInputs<VertexDescriptor, EdgeDescriptor> {
        let inputs = FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>()
        inputs.prefix = { vertex, _, _ in
            if forTraversal && cache.keepsListing { return streamIncidences(outgoingEdges(of: vertex)) }
            // The key can invalidate during the first probe. Read from a
            // snapshot and keep the original revision for the whole miss.
            let revision = cache.revision
            if cache.keepsListing || !cache.hasRow(cache.outgoing, at: vertex) {
                if let reader = pendingProjection(at: vertex, incoming: false),
                    let next = reader.startListing?(rowCancellation)
                {
                    cache.retainInput(reader, at: vertex, revision: revision)
                    return next
                }
            }
            return streamIncidences(graphForMiss(since: revision).listingRow(at: vertex))
        }
        return inputs
    }

    @usableFromInline
    func selectionSymmetry() -> Bool where Base: UndirectedIncidenceGraph {
        guard cache.capacity != 0, let selection = base as? any SelectedRowListing else { return base.exposesBothIncidences }
        let cancellation = cache.cancellation
        guard !cancellation.hasRunOut else { return false }
        if selection.keepsPairs { return !cancellation.hasRunOut }
        func check<G: SelectedRowListing>(_ graph: G) -> Bool {
            hasCompletePairs { visit in
                for vertex in graph.vertices() {
                    guard !cancellation.hasRunOut, let key = vertex as? VertexDescriptor else { return false }
                    for edge in cancellation.elements(listingRow(at: key)) { visit(edge) }
                }
                return !cancellation.hasRunOut
            }
        }
        return check(selection)
    }
}
