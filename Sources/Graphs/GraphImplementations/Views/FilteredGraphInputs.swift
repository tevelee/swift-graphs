// Copies, narrower filters and reversed rows share raw inputs, never visibility decisions.
// A row created before the symmetry check consults the same storage at iteration time.
@usableFromInline
final class FilteredGraphInputs<Vertex, Edge> {
    @usableFromInline var vertices: [Vertex]?
    @usableFromInline var edges: [Edge]?
    // Unlike an edge list, a saved traversal can contain both orientations.
    // A saved route creates one cursor per iteration. Ordinary row filters
    // need no storage for its vertex and edge iterators.
    var makeSelection: (() -> Selection)?
    @usableFromInline var selection: Selection? { makeSelection?() }

    // Keep an independent cursor per iteration. A prefix of the listing
    // need only touch the rows that supply it.
    @usableFromInline
    struct Selection: Sequence, IteratorProtocol {
        var vertices: IndexingIterator<[Vertex]>
        let row: (Vertex) -> [Edge]
        let cancellation: GraphCancellation
        var edges: IndexingIterator<[Edge]>?

        @usableFromInline
        mutating func next() -> Edge? {
            while !cancellation.hasRunOut {
                if let edge = edges?.next() { return edge }
                guard let vertex = vertices.next() else { return nil }
                edges = row(vertex).makeIterator()
            }
            return nil
        }
    }

    // A provider can hand out a collection only once. Keep the collection
    // itself so an early symmetry decision need not materialize its suffix.
    var vertexListing: (any Collection)?
    var edgeListing: (any Sequence)?

    // A view can share storage for a later symmetry check before any
    // request needs to replay an incidence row.
    @inlinable var retainsRows: Bool { row != nil || paired != nil || prefix != nil }

    @usableFromInline var row: ((Vertex) -> LazyMapSequence<[Edge], Edge>?)?
    @usableFromInline var paired: SharedIncidenceRows<Vertex, Edge>?
    @usableFromInline var prefix: ((Vertex, Bool, GraphCancellation) -> (Int) -> Edge?)?
    var listing: ((Vertex) -> LazyMapSequence<[Edge], Edge>)?
    @usableFromInline init() {}
}

extension FilteredGraphInputs where Vertex: Hashable {
    // A flat listing suffices for edges(), but a later sort or reduction needs
    // the original order of each row independently of its traversal order.
    func useSelection(_ vertices: [Vertex], rows: [Vertex: [Edge]], separateListing: Bool, cancellation: GraphCancellation) {
        makeSelection = {
            .init(vertices: vertices.makeIterator(), row: { rows[$0] ?? [] }, cancellation: cancellation)
        }
        if separateListing {
            listing = { (rows[$0] ?? []).lazy.map(unchangedIncidence) }
        }
    }

    // On a reversed selection, enumeration and incoming traversal can share
    // the same producer. Keep the reader that already owns it, including any
    // ordering that applies only to traversal.
    @usableFromInline
    func retainIncoming(_ incoming: SharedIncidenceRows<Vertex, Edge>.Read?) {
        guard let incoming, let row else { return }
        paired = .init(
            outgoing: { vertex, _ in row(vertex) ?? [].lazy.map(unchangedIncidence) },
            incoming: incoming
        )
        self.row = nil
    }

    @usableFromInline
    func retainListing(
        of vertices: [Vertex],
        cancellation: GraphCancellation,
        read: (Vertex) -> LazyMapSequence<[Edge], Edge>?
    ) -> Bool {
        var original: [Vertex: [Edge]] = [:]
        for vertex in cancellation.elements(vertices) {
            guard let edges = read(vertex), !cancellation.hasRunOut else { return false }
            let values = cancellation.collected(edges)
            guard !cancellation.hasRunOut else { return false }
            if !values.isEmpty { original[vertex] = values }
        }
        guard !cancellation.hasRunOut else { return false }
        useSelection(vertices, rows: original, separateListing: true, cancellation: cancellation)
        return true
    }
}

extension FilteredGraphInputs {
    @usableFromInline
    func suppliedVertices<G: VertexListGraph>(_ graph: G) -> G.Vertices {
        if let listing = vertexListing as? G.Vertices { return listing }
        let listing = graph.vertices()
        if !(G.self is any RepeatableIncidenceRows.Type), !graph.hasRunOut {
            vertexListing = listing as? any Collection
        }
        return listing
    }

    @usableFromInline
    func suppliedEdges<G: EdgeListGraph>(_ graph: G) -> G.Edges {
        if let listing = edgeListing as? G.Edges { return listing }
        let listing = graph.edges()
        if !(G.self is any RepeatableIncidenceRows.Type), graph.canReplayEdgeListing, !graph.hasRunOut {
            edgeListing = listing
        }
        return listing
    }
}

// Mapping a stored edge to its forward incidence preserves repeatability.
private protocol RepeatableEdges {}
extension UndirectedGraphView.Edges: RepeatableEdges where Base.Edges: Collection {}

extension EdgeListGraph {
    // This describes one listing, not whether the provider can reopen it.
    var canReplayEdgeListing: Bool {
        Edges.self is any Collection.Type || Edges.self is any RepeatableEdges.Type
    }
}

// An array already holds the whole row. Retain it once, even when the
// producer is single-pass, and evaluate predicates only up to the match.
@usableFromInline
protocol ArrayRowFilter: IncidenceGraph where VertexDescriptor: Hashable {
    func arrayReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>?
}

extension FilteredGraphView: ArrayRowFilter where VertexDescriptor: Hashable, Base.OutgoingEdges == [Base.EdgeDescriptor] {
    @usableFromInline
    func orderedInput(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        materializesOrderedRows(Base.self) ? directedRowReader(base, at: vertex) : nil
    }

    @inlinable
    func arrayReader(at vertex: VertexDescriptor) -> IncidenceReader<VertexDescriptor, EdgeDescriptor>? {
        guard inputs == nil, !cancellation.enabled else { return nil }
        var view = self
        view.inputs = Inputs()
        if let read = orderedInput(at: vertex) {
            // Preserve the reader across a cancelled sort and retry.
            view.inputs?.prefix = { _, _, policy in
                let row = read(false, policy)
                return { index in index < row.count ? row[index] : nil }
            }
        } else {
            var saved: [EdgeDescriptor]?
            view.inputs?.prefix = { vertex, _, _ in
                let row = saved ?? base.outgoingEdges(of: vertex)
                saved = row
                return { index in index < row.count ? row[index] : nil }
            }
        }
        return .init(lookup: view.matchingEdge(at: vertex)) { _, cancellation in
            if cancellation.enabled { return Array(view.checkedView().outgoingEdges(of: vertex)) }
            return Array(view.outgoingEdges(of: vertex))
        }
    }
}
