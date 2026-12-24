import OrderedCollections

/// A view of a graph that filters vertices and edges based on predicates.
///
/// This view provides a filtered perspective of the underlying graph by
/// including only vertices and edges that satisfy the given predicates.
/// This is useful for creating subgraphs or focusing on specific parts of a graph.
///
/// Checking the symmetry of an undirected graph can consume a single-pass
/// vertex or edge list. The view retains those inputs and, for hashable
/// vertices, rows read by the check. When both directions use the same
/// underlying rows, incoming queries replay them in their original order.
/// This can take O(V + E) space.
/// A provider may supply a collection only once. Copies and chained filters
/// share the retained inputs and evaluate their own predicates. Create a fresh view
/// if the underlying sequences change.
public struct FilteredGraphView<Base: IncidenceGraph>: Graph {
    public typealias VertexDescriptor = Base.VertexDescriptor
    public typealias EdgeDescriptor = Base.EdgeDescriptor

    @usableFromInline typealias Inputs = FilteredGraphInputs<VertexDescriptor, EdgeDescriptor>
    @usableFromInline var inputs: Inputs?

    // A replay still belongs to the task reading it.
    @usableFromInline
    struct Replay<Value> {
        @usableFromInline var iterator: IndexingIterator<[Value]>
        @usableFromInline let cancellation = GraphCancellation(Base.self)

        @inlinable init(_ values: [Value]) {
            iterator = values.makeIterator()
        }

        @inlinable mutating func next() -> Value? {
            cancellation.hasRunOut ? nil : iterator.next()
        }
    }

    public let base: Base
    public let includeVertex: (VertexDescriptor) -> Bool
    public let includeEdge: (EdgeDescriptor) -> Bool

    // A vertex restriction keeps or removes both orientations together.
    @usableFromInline var filtersEdges = true
    // An induced view must reject excluded queries before calling a
    // user-supplied vertex predicate. Only edge-only filters can be fused.
    @usableFromInline var filtersOnlyEdges = false
    // A row still needs the full vertex predicate at its origin. At the
    // other end, the edge predicate may already have checked earlier rules.
    @usableFromInline var remainingVertexRule: ((VertexDescriptor) -> Bool)?
    @usableFromInline let selection = EndpointSelection<Base>()
    // A chained edge predicate has already checked the previous view's endpoints.
    // Keep that pair for this lookup without caching across calls.
    @usableFromInline var retainedEndpoints: ((EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)?)?

    @usableFromInline let cancellation = GraphCancellation(Base.self)

    /// Creates a new filtered graph view.
    ///
    /// - Parameters:
    ///   - base: The underlying graph to filter
    ///   - includeVertex: A predicate that determines which vertices to include
    ///   - includeEdge: A predicate that determines which edges to include
    @inlinable
    public init(
        base: Base,
        includeVertex: @escaping (VertexDescriptor) -> Bool,
        includeEdge: @escaping (EdgeDescriptor) -> Bool
    ) {
        self.base = base
        self.includeVertex = includeVertex
        remainingVertexRule = includeVertex
        self.includeEdge = includeEdge
        inputs = Base.self is any UndirectedIncidenceGraph.Type ? Inputs() : nil
    }
}

extension FilteredGraphView: VertexListGraph where Base: VertexListGraph {
    public struct Vertices: Sequence {
        @usableFromInline
        let baseVertices: Base.Vertices?
        @usableFromInline
        var retained: Replay<VertexDescriptor>?
        @usableFromInline
        let predicate: (Base.VertexDescriptor) -> Bool

        @inlinable
        public init(baseVertices: Base.Vertices, predicate: @escaping (Base.VertexDescriptor) -> Bool) {
            self.baseVertices = baseVertices
            self.predicate = predicate
        }
        @inlinable
        init(retained: [VertexDescriptor], predicate: @escaping (VertexDescriptor) -> Bool) {
            self.retained = Replay(retained)
            baseVertices = nil
            self.predicate = predicate
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(baseIterator: baseVertices?.makeIterator(), retained: retained, predicate: predicate)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline var baseIterator: Base.Vertices.Iterator?
            @usableFromInline var retained: Replay<VertexDescriptor>?
            @usableFromInline let predicate: (Base.VertexDescriptor) -> Bool
            @usableFromInline let cancellation = GraphCancellation(Base.self)

            @inlinable
            init(baseIterator: Base.Vertices.Iterator?, retained: Replay<VertexDescriptor>?, predicate: @escaping (VertexDescriptor) -> Bool) {
                self.baseIterator = baseIterator
                self.retained = retained
                self.predicate = predicate
            }

            @inlinable
            public mutating func next() -> Base.VertexDescriptor? {
                // A cancelled predicate can leave the underlying cursor ready for another task.
                guard let vertex = advance() else {
                    retained = nil
                    baseIterator = nil
                    return nil
                }
                return vertex
            }

            @inlinable
            mutating func advance() -> Base.VertexDescriptor? {
                while !cancellation.hasRunOut, let v = retained?.next() ?? baseIterator?.next(), !cancellation.hasRunOut {
                    if predicate(v) { return cancellation.hasRunOut ? nil : v }
                }
                return nil
            }
        }
    }
    @inlinable
    public func vertices() -> Vertices {
        if let vertices = inputs?.vertices { return .init(retained: vertices, predicate: includeVertex) }
        return .init(baseVertices: inputs?.suppliedVertices(base) ?? base.vertices(), predicate: includeVertex)
    }

    @inlinable
    public var vertexCount: Int { cancellation.readCount(vertices().count) ?? 0 }
}

extension FilteredGraphView: EdgeListGraph where Base: EdgeListGraph {
    public struct Edges: Sequence {
        @usableFromInline let baseEdges: Base.Edges?
        @usableFromInline let predicate: (EdgeDescriptor) -> Bool
        @usableFromInline let projected: [EdgeDescriptor]?
        @usableFromInline var selection: Inputs.Selection?

        @inlinable
        public init(baseEdges: Base.Edges, predicate: @escaping (EdgeDescriptor) -> Bool) {
            self.baseEdges = baseEdges
            self.predicate = predicate
            projected = nil
        }

        @inlinable
        init(projected: [EdgeDescriptor], predicate: @escaping (EdgeDescriptor) -> Bool = { _ in true }) {
            baseEdges = nil
            self.predicate = predicate
            self.projected = projected
        }

        @inlinable
        init(selection: Inputs.Selection, predicate: @escaping (EdgeDescriptor) -> Bool) {
            baseEdges = nil
            self.predicate = predicate
            projected = nil
            self.selection = selection
        }

        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(baseIterator: baseEdges?.makeIterator(), predicate: predicate, projected: projected.map { Replay($0) }, selection: selection)
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline var baseIterator: Base.Edges.Iterator?
            @usableFromInline let predicate: (EdgeDescriptor) -> Bool
            @usableFromInline var projected: Replay<EdgeDescriptor>?
            @usableFromInline var selection: Inputs.Selection?
            @usableFromInline let cancellation = GraphCancellation(Base.self)

            @inlinable
            init(
                baseIterator: Base.Edges.Iterator?,
                predicate: @escaping (EdgeDescriptor) -> Bool,
                projected: Replay<EdgeDescriptor>?,
                selection: Inputs.Selection?
            ) {
                self.baseIterator = baseIterator
                self.predicate = predicate
                self.projected = projected
                self.selection = selection
            }

            @inlinable
            public mutating func next() -> EdgeDescriptor? {
                while !cancellation.hasRunOut, let edge = projected?.next() ?? baseIterator?.next() ?? selection?.next(),
                    !cancellation.hasRunOut
                {
                    if predicate(edge), !cancellation.hasRunOut { return edge }
                }
                projected = nil
                baseIterator = nil
                selection = nil
                return nil
            }
        }
    }

    @usableFromInline
    func projectedListing() -> Edges? {
        guard let paired = self as? any FilteredIncidences, let edges = paired.projectedEdges() as? [EdgeDescriptor] else { return nil }
        return Edges(projected: edges)
    }

    /// Lists one representative per edge of a symmetric view. Once a filter splits a pair,
    /// all surviving orientations become directed edges, including any pairs still intact.
    @inlinable
    public func edges() -> Edges {
        if let listing = projectedListing() { return listing }
        if let retained = inputs?.edges {
            return Edges(projected: retained, predicate: { visibleEndpoints(of: $0) != nil })
        } else if let selection = inputs?.selection {
            return Edges(selection: selection, predicate: { visibleEndpoints(of: $0) != nil })
        }
        if let inputs, inputs.row != nil, !sortsOutgoingRows(Base.self), let listing = base.selectedEdges(using: inputs) {
            return Edges(baseEdges: listing, predicate: { visibleEndpoints(of: $0) != nil })
        }
        return Edges(baseEdges: inputs?.suppliedEdges(base) ?? base.edges(), predicate: { visibleEndpoints(of: $0) != nil })
    }

    @inlinable
    public var edgeCount: Int {
        cancellation.readCount(countedPairs() ?? edges().count) ?? 0
    }

    @usableFromInline
    func countedPairs() -> Int? { pairCounts(exhaustive: true)?.edgeCount }
}

// A plain undirected view can check a pair directly, without hashing identities,
// indexing vertices or building an array of the retained incidences.
extension FilteredGraphView {
    private struct PairCounts {
        var complete = 0
        var singles = 0

        var symmetric: Bool { singles == 0 }
        var edgeCount: Int { symmetric ? complete : 2 * complete + singles }
    }

    // One split settles symmetry. Only edgeCount needs the remaining pairs.
    private func pairCounts(exhaustive: Bool = false) -> PairCounts? {
        func count<G: PairedEdgeList>(_ graph: G) -> PairCounts? {
            guard let keepVertex = includeVertex as? (G.VertexDescriptor) -> Bool,
                let keepEdge = includeEdge as? (G.EdgeDescriptor) -> Bool,
                graph.canReplayEdgeListing
            else { return nil }

            var counts = PairCounts()
            for edge in inputs?.suppliedEdges(graph) ?? graph.edges() {
                let forward = keepEdge(edge)
                let backward = keepEdge(graph.opposite(of: edge))
                guard forward || backward, let source = graph.source(of: edge), keepVertex(source),
                    let destination = graph.destination(of: edge), keepVertex(destination)
                else { continue }
                if forward && backward {
                    counts.complete += 1
                } else {
                    counts.singles += 1
                    if !exhaustive { break }
                }
            }
            return counts
        }
        guard inputs?.makeSelection == nil, let paired = base as? any PairedEdgeList else { return nil }
        return count(paired)
    }
}

extension FilteredGraphView: IncidenceGraph {
    public struct OutgoingEdges: Sequence {
        @usableFromInline
        let base: Base
        @usableFromInline
        let vertex: Base.VertexDescriptor
        @usableFromInline
        var includesSource = true
        @usableFromInline var nestedSelection = false
        @usableFromInline var incoming = false
        @usableFromInline
        var inputs: Inputs?
        @usableFromInline
        var vertexOk: ((Base.VertexDescriptor) -> Bool)?
        @usableFromInline
        let edgeOk: (Base.EdgeDescriptor) -> Bool

        @inlinable
        public init(
            base: Base,
            vertex: Base.VertexDescriptor,
            vertexOk: @escaping (Base.VertexDescriptor) -> Bool,
            edgeOk: @escaping (Base.EdgeDescriptor) -> Bool
        ) {
            self.base = base
            self.vertex = vertex
            self.vertexOk = vertexOk
            self.edgeOk = edgeOk
        }
        @inlinable
        public func makeIterator() -> Iterator {
            Iterator(self)
        }

        @inlinable @inline(__always)
        static func accepts(
            _ edge: EdgeDescriptor,
            in base: Base,
            edgeOk: (EdgeDescriptor) -> Bool,
            vertexOk: ((VertexDescriptor) -> Bool)?,
            cancellation: GraphCancellation
        ) -> Bool {
            guard edgeOk(edge), !cancellation.hasRunOut else { return false }
            guard let vertexOk else { return true }
            guard let destination = base.destination(of: edge), !cancellation.hasRunOut else { return false }
            return vertexOk(destination) && !cancellation.hasRunOut
        }

        public struct Iterator: IteratorProtocol {
            @usableFromInline
            var baseIterator: Base.OutgoingEdges.Iterator?
            @usableFromInline var readSelected: Read?
            @usableFromInline
            var retained: LazyMapSequence<[EdgeDescriptor], EdgeDescriptor>.Iterator?
            @usableFromInline var prefix: ((Int) -> EdgeDescriptor?)?
            @usableFromInline var position = 0
            @usableFromInline let cancellation = GraphCancellation(Base.self)
            @usableFromInline
            let base: Base
            @usableFromInline
            let edgeOk: (Base.EdgeDescriptor) -> Bool
            @usableFromInline
            let vertexOk: ((Base.VertexDescriptor) -> Bool)?

            @inlinable
            internal init(_ edges: OutgoingEdges) {
                if edges.includesSource && !cancellation.hasRunOut {
                    if let prefix = edges.inputs?.prefix {
                        self.prefix = prefix(edges.vertex, edges.incoming, cancellation)
                    } else if let rows = edges.inputs?.paired {
                        let row = edges.incoming ? rows.incoming : rows.outgoing
                        retained = row(edges.vertex, cancellation).makeIterator()
                    } else if !edges.incoming, let values = edges.inputs?.row?(edges.vertex) {
                        retained = values.makeIterator()
                    } else {
                        baseIterator = edges.base.outgoingEdges(of: edges.vertex).makeIterator()
                        // The view already checked the base at construction.
                        if edges.nestedSelection { readSelected = Self.selectedReader() }
                    }
                }
                base = edges.base
                edgeOk = edges.edgeOk
                vertexOk = edges.vertexOk
            }

            // Endpoint lookup needs the same input order and cursor as traversal,
            // but checks the candidate's visibility and endpoints together.
            @inlinable
            mutating func nextInput() -> Base.EdgeDescriptor? {
                guard !cancellation.hasRunOut,
                    let edge = prefix?(position) ?? retained?.next() ?? baseIterator?.next(),
                    !cancellation.hasRunOut
                else { return nil }
                position += 1
                return edge
            }

            @inlinable
            public mutating func next() -> Base.EdgeDescriptor? {
                guard let edge = advance() else {
                    prefix = nil
                    retained = nil
                    baseIterator = nil
                    return nil
                }
                return edge
            }

            @inlinable
            mutating func advance() -> Base.EdgeDescriptor? {
                // Only nested selections need to pass an endpoint between
                // iterators. A plain row can return each descriptor directly.
                if readSelected != nil { return nextSelectedEdge() }
                while let edge = nextInput() {
                    if OutgoingEdges.accepts(edge, in: base, edgeOk: edgeOk, vertexOk: vertexOk, cancellation: cancellation) {
                        return edge
                    }
                }
                return nil
            }
        }
    }
    @inlinable
    public func outgoingEdges(of vertex: VertexDescriptor) -> OutgoingEdges {
        var row = OutgoingEdges(base: base, vertex: vertex, vertexOk: includeVertex, edgeOk: includeEdge)
        row.includesSource = !cancellation.hasRunOut && includeVertex(vertex)
        row.nestedSelection = selection.readPair != nil
        row.vertexOk = remainingVertexRule
        row.inputs = inputs
        return row
    }
    @inlinable
    func visibleEndpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        // Each retained pair has passed every vertex rule up to the
        // previous edge filter. Checking the whole chain again here
        // would turn a single endpoint query into quadratic work.
        // An edge-only filter has no vertex rule. Still validate both
        // endpoints, including those supplied by a nested selection.
        if filtersOnlyEdges, !cancellation.enabled {
            if let retainedEndpoints { return retainedEndpoints(edge) }
            guard includeEdge(edge) else { return nil }
            return selection.resolve(edge, in: base) { _ in true }
        }
        return checkedEndpoints(of: edge) { remainingVertexRule?($0) ?? true }
    }

    @inlinable
    func checkedEndpoints(
        of edge: EdgeDescriptor,
        including keep: (VertexDescriptor) -> Bool
    ) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        func accepted(_ vertex: VertexDescriptor) -> Bool {
            !cancellation.hasRunOut && keep(vertex) && !cancellation.hasRunOut
        }
        guard !cancellation.hasRunOut else { return nil }
        if let retainedEndpoints {
            guard let pair = retainedEndpoints(edge), accepted(pair.source), accepted(pair.destination) else { return nil }
            return pair
        }
        guard includeEdge(edge), !cancellation.hasRunOut else { return nil }
        return selection.resolve(edge, in: base, including: accepted)
    }

    @inlinable
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { visibleEndpoints(of: edge)?.source }

    @inlinable
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { visibleEndpoints(of: edge)?.destination }

    @inlinable
    public func outDegree(of vertex: VertexDescriptor) -> Int {
        cancellation.readCount(outgoingEdges(of: vertex).count) ?? 0
    }
}

extension FilteredGraphView: BidirectionalGraph where Base: BidirectionalGraph {
    @inlinable
    public func incomingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        var row = FilteredGraphView<ReversedGraphView<Base>>.OutgoingEdges(
            base: base.reversed(),
            vertex: vertex,
            vertexOk: includeVertex,
            edgeOk: includeEdge
        )
        row.includesSource = !cancellation.hasRunOut && includeVertex(vertex)
        row.nestedSelection = selection.readPair != nil
        row.vertexOk = remainingVertexRule
        row.inputs = inputs
        row.incoming = true
        return row
    }

    @inlinable
    public func inDegree(of vertex: VertexDescriptor) -> Int { cancellation.readCount(incomingEdges(of: vertex).count) ?? 0 }
}

// Edge-only graphs can list many representatives ending at the same vertex.
// Index its row once per pass when vertex descriptors support hashing.
private protocol IndexedOppositeIncidences: UndirectedIncidenceGraph {
    func oppositeLookup() -> (VertexDescriptor, EdgeIdentity) -> [EdgeDescriptor]
    func retainRows()
}

extension FilteredGraphView: SelectedEndpoints {
    // A vertex-induced list can consume its own rows to determine symmetry.
    // Probe through this view so enumeration and reverse lookup can replay them.
    func selectionIsSymmetric() -> Bool {
        guard usesSelectedRows else { return base.isUndirected }
        (self as? any IndexedOppositeIncidences)?.retainRows()
        return isUndirected
    }

    func prepareSelectedPairs() -> Bool {
        if !filtersEdges && base.prepareIncidencePairs() { return true }
        // Keep only the rows visited by the narrower selection. A subsequent
        // traversal must still see them even if the input was single-pass.
        (self as? any IndexedOppositeIncidences)?.retainRows()
        return false
    }
}

extension FilteredGraphView: IndexedOppositeIncidences where Base: UndirectedIncidenceGraph, VertexDescriptor: Hashable {
    fileprivate func retainRows() {
        guard inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil else { return }
        if usesSelectedRows && retainSelectedRows() { return }
        if let rows = base.pairedRows() {
            if let opposite = rows.opposite, base is any PairedEdgeList, !(Base.OutgoingEdges.self is any Collection.Type) {
                retainPrefixes(singleRow: false, opposite: opposite)
            } else {
                inputs?.paired = rows
            }
        } else if !(Base.self is any RepeatableIncidenceRows.Type) || !(Base.OutgoingEdges.self is any Collection.Type) {
            let graph = base.memoized()
            inputs?.row = { graph.outgoingEdges(of: $0).lazy.map(unchangedIncidence) }
        }
    }

    fileprivate func oppositeLookup() -> (VertexDescriptor, EdgeIdentity) -> [EdgeDescriptor] {
        retainRows()
        func grouped<S: Sequence>(_ edges: S) -> [EdgeIdentity: [EdgeDescriptor]] where S.Element == EdgeDescriptor {
            guard cancellation.enabled else { return Dictionary(grouping: edges, by: base.edgeIdentity) }
            // A retained row can outlive the cancellable iterator that filled it.
            return Dictionary(grouping: cancellation.elements(edges), by: base.edgeIdentity)
        }
        let rows = base.vertexMap { vertex in
            if let row = inputs?.row?(vertex) { return grouped(row) }
            return grouped(base.outgoingEdges(of: vertex))
        }.memoized()
        return { vertex, identity in rows[vertex][identity] ?? [] }
    }
}

/// A filtered undirected graph stays undirected, so algorithms still walk each of its edges once, unless the
/// edge predicate hides one of an edge's two incidences.
extension FilteredGraphView: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Returns the identity the base graph gives the edge.
    @inlinable
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether the filter keeps or hides the two incidences of each edge together.
    /// A vertex-only restriction preserves known symmetry without enumerating the graph.
    /// When a selection may have split a pair, check only the rows that remain visible.
    /// An arbitrary edge predicate requires a vertex list or edge list to verify symmetry.
    public var exposesBothIncidences: Bool {
        guard !cancellation.hasRunOut else { return false }
        if !filtersEdges && (usesSelectedRows ? base.prepareIncidencePairs() : base.exposesBothIncidences) { return !cancellation.hasRunOut }
        let symmetric: Bool
        if let counts = pairCounts() {
            symmetric = counts.symmetric
        } else {
            symmetric = hasCompletePairs(in: visitIncidences)
        }
        guard !cancellation.hasRunOut else { return false }
        // A split makes the next undirected view read both directions. Even when
        // the edge list answered the symmetry check, they can share one raw row.
        if !symmetric, base is any PairedIncidenceSource {
            (self as? any IndexedOppositeIncidences)?.retainRows()
        }
        return symmetric
    }

    /// Visit both ends even if the edge list only gives us one representative.
    private func visitIncidences(_ visit: (EdgeDescriptor) -> Void) -> Bool {
        // A saved selection can supply every orientation in its original
        // order. Project pairs only after applying this view's predicates.
        if let selection = inputs?.selection {
            // Symmetry visits complete rows. Walk the arrays directly
            // instead of resuming the listing iterator for every edge.
            for vertex in selection.vertices {
                guard !cancellation.hasRunOut else { return false }
                for edge in selection.row(vertex) {
                    guard !cancellation.hasRunOut else { return false }
                    if visibleEndpoints(of: edge) != nil { visit(edge) }
                }
            }
            return !cancellation.hasRunOut
        }

        func edges<G: EdgeListGraph>(_ graph: G) -> [EdgeDescriptor]? {
            if let retained = inputs?.edges { return retained }
            let values = Array(inputs?.suppliedEdges(graph) ?? graph.edges()) as? [EdgeDescriptor]
            if !graph.canReplayEdgeListing, !base.hasRunOut { inputs?.edges = values }
            return values
        }

        // Count and traversal must use the same representatives. The opposite
        // is known even on a graph that also offers a vertex listing.
        func opposite<G: PairedEdgeList>(_ graph: G) -> ((EdgeDescriptor) -> EdgeDescriptor)? {
            graph.opposite(of:) as? (EdgeDescriptor) -> EdgeDescriptor
        }
        if !usesSelectedRows, let paired = base as? any PairedEdgeList, !paired.canReplayEdgeListing,
            let reverse = opposite(paired), let listed = edges(paired)
        {
            for edge in listed {
                guard !base.hasRunOut else { return false }
                if visibleEndpoints(of: edge) != nil { visit(edge) }
                let other = reverse(edge)
                if visibleEndpoints(of: other) != nil { visit(other) }
            }
            return true
        }

        func vertices<G: VertexListGraph>(_ graph: G) -> [VertexDescriptor]? {
            if let retained = inputs?.vertices { return retained }
            let values = Array(inputs?.suppliedVertices(graph) ?? graph.vertices()) as? [VertexDescriptor]
            if !(G.Vertices.self is any Collection.Type), !base.hasRunOut { inputs?.vertices = values }
            return values
        }
        if let list = base as? any VertexListGraph, let vertices = vertices(list) {
            (self as? any IndexedOppositeIncidences)?.retainRows()
            let view = inListingOrder
            for vertex in vertices {
                guard !base.hasRunOut else { return false }
                for edge in view.outgoingEdges(of: vertex) { visit(edge) }
            }
            return true
        }

        guard let list = base as? any EdgeListGraph, let edges = edges(list) else { return false }
        return visitIncidences(of: edges, visit)
    }

    // Without a vertex list, recover the opposite incidence from each representative.
    private func visitIncidences(of edges: [EdgeDescriptor], _ visit: (EdgeDescriptor) -> Void) -> Bool {
        guard !cancellation.hasRunOut else { return false }
        let paired = base.exposesBothIncidences
        typealias Lookup = (VertexDescriptor, EdgeIdentity) -> [EdgeDescriptor]
        func lookup<G: IndexedOppositeIncidences>(_ graph: G) -> Lookup? { graph.oppositeLookup() as? Lookup }
        func scan(_ vertex: VertexDescriptor, _ identity: EdgeIdentity) -> [EdgeDescriptor] {
            var matches: [EdgeDescriptor] = []
            cancellation.forEach(base.outgoingEdges(of: vertex)) { other in
                if edgeIdentity(of: other) == identity { matches.append(other) }
            }
            return matches
        }
        var indexed: Lookup?
        if paired, let view = self as? any IndexedOppositeIncidences { indexed = lookup(view) }
        for edge in edges {
            guard !cancellation.hasRunOut else { return false }
            // Each representative stands for one occurrence. Looking up an
            // entire row by identity would replay equal parallel links.
            if paired, let oriented = edge as? any OrientedIncidence, let opposite = oriented.opposite as? EdgeDescriptor {
                if visibleEndpoints(of: opposite) != nil { visit(opposite) }
            } else if paired, let destination = base.destination(of: edge) {
                guard !cancellation.hasRunOut else { return false }
                let identity = edgeIdentity(of: edge)
                guard !cancellation.hasRunOut else { return false }
                let others = indexed?(destination, identity) ?? scan(destination, identity)
                guard !cancellation.hasRunOut else { return false }
                for other in others where visibleEndpoints(of: other) != nil { visit(other) }
                if others.count == 2 { continue }  // Both incidences of a loop belong to its destination.
            }
            if visibleEndpoints(of: edge) != nil { visit(edge) }
        }
        return true
    }
}

// Only an undirected base may need a different edge list after filtering.
private protocol FilteredIncidences {
    associatedtype Edge
    func projectedEdges() -> [Edge]?
}

extension FilteredGraphView: FilteredIncidences where Base: UndirectedIncidenceGraph {
    fileprivate func projectedEdges() -> [EdgeDescriptor]? {
        guard !cancellation.hasRunOut else { return [] }
        if usesSelectedRows || inputs?.makeSelection != nil {
            if !filtersEdges && base.prepareIncidencePairs() { return nil }
            return projectEdges(in: visitIncidences)
        }
        let symmetric = exposesBothIncidences
        guard !cancellation.hasRunOut else { return [] }
        if symmetric == base.exposesBothIncidences { return nil }
        var edges: [EdgeDescriptor] = []
        var pairs = IncidencePairs<EdgeDescriptor, EdgeIdentity>()
        _ = visitIncidences { edge in
            if !symmetric || pairs.insert(edge, identity: edgeIdentity(of: edge)) { edges.append(edge) }
        }
        return edges
    }
}

// MARK: - Convenience Methods for Creating FilteredGraphView

extension IncidenceGraph {
    /// Returns a filtered view of this graph based on vertex and edge predicates.
    ///
    /// - Parameters:
    ///   - includeVertex: Predicate to determine which vertices to include
    ///   - includeEdge: Predicate to determine which edges to include
    /// - Returns: A `FilteredGraphView` with the specified filtering applied
    @inlinable
    public func filtered(
        includeVertex: @escaping (VertexDescriptor) -> Bool = { _ in true },
        includeEdge: @escaping (EdgeDescriptor) -> Bool = { _ in true }
    ) -> FilteredGraphView<Self> {
        FilteredGraphView(base: self, includeVertex: includeVertex, includeEdge: includeEdge)
    }

    /// Returns a view containing only vertices that satisfy the given predicate.
    /// Both incidences of an undirected edge survive when both endpoints pass,
    /// even when the graph has no vertex list or edge list.
    ///
    /// - Parameter predicate: The condition that vertices must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified vertices
    @inlinable
    public func filterVertices(where predicate: @escaping (VertexDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = filtered(includeVertex: predicate)
        view.filtersEdges = false
        return view
    }

    /// Returns a view containing only edges that satisfy the given predicate.
    ///
    /// - Parameter predicate: The condition that edges must satisfy
    /// - Returns: A `FilteredGraphView` with only the specified edges
    @inlinable
    public func filterEdges(where predicate: @escaping (EdgeDescriptor) -> Bool) -> FilteredGraphView<Self> {
        var view = filtered(includeEdge: predicate)
        view.filtersOnlyEdges = true
        if view.selection.readPair != nil { view.remainingVertexRule = nil }
        return view
    }
}

extension Sequence {
    @inlinable
    var count: Int {
        var result = 0
        for _ in self {
            result += 1
        }
        return result
    }
}

extension FilteredGraphView: VertexPropertyGraph where Base: VertexPropertyGraph {
    @inlinable
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension FilteredGraphView: EdgePropertyGraph where Base: EdgePropertyGraph {
    @inlinable
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension FilteredGraphView: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension FilteredGraphView {
    /// Adapts a base-graph cost for use on this view.
    /// The cost sees the base graph, including vertices and edges hidden by the filter.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }
}

extension FilteredGraphView: PairedIncidenceSource where Base: PairedIncidenceSource {
    func sharedRows() -> SharedIncidenceRows<VertexDescriptor, EdgeDescriptor> {
        if inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil {
            inputs?.paired = base.sharedRows()
        }
        // An inner filter can split a pair. Evaluate it separately in each direction.
        typealias Rows = SharedIncidenceRows<VertexDescriptor, EdgeDescriptor>
        return .init(
            outgoing: Rows.memoizing { vertex, cancellation in reader(at: vertex)(false, cancellation) },
            incoming: Rows.memoizing { vertex, cancellation in reader(at: vertex)(true, cancellation) }
        )
    }

    // A cache entry needs one vertex. A saved search shares prefixes
    // across reached vertices, including both directions of a split pair.
    func sharingPairedRows(at vertex: VertexDescriptor? = nil) -> Self {
        guard inputs?.row == nil, inputs?.paired == nil, inputs?.prefix == nil else { return self }
        var view = self
        view.inputs = Inputs()
        if Base.self is any ReversibleIncidenceRows.Type {
            view.retainPrefixes(singleRow: vertex != nil) { $0.opposite }
        } else if let vertex {
            let read = base.reader(at: vertex)
            view.inputs?.paired = .init(
                outgoing: { _, policy in read(false, policy).lazy.map(unchangedIncidence) },
                incoming: { _, policy in read(true, policy).lazy.map(unchangedIncidence) }
            )
        } else {
            view.inputs?.paired = base.sharedRows()
        }
        return view
    }

    func reader(at vertex: VertexDescriptor, needsLookup: Bool) -> IncidenceReader<VertexDescriptor, EdgeDescriptor> {
        let view = sharingPairedRows(at: vertex)
        return .init(lookup: needsLookup ? view.matchingEdge(at: vertex) : nil) { incoming, cancellation in
            if cancellation.enabled && !view.cancellation.enabled {
                let checked = view.checkedView()
                return incoming ? Array(checked.incomingEdges(of: vertex)) : Array(checked.outgoingEdges(of: vertex))
            }
            return incoming ? Array(view.incomingEdges(of: vertex)) : view.outgoingEdges(of: vertex).collected()
        }.streaming(view, at: vertex)
    }
}

extension FilteredGraphView where VertexDescriptor: Hashable {
    // Replay the prefix seen so far. Only paired rows use the opposite orientation.
    func retainPrefixes(singleRow: Bool, opposite: @escaping (EdgeDescriptor) -> EdgeDescriptor) {
        var rows = IncidencePrefixes<VertexDescriptor, Base.OutgoingEdges.Iterator>(singleRow: singleRow)
        inputs?.prefix = { [base, cancellation] vertex, incoming, _ in
            let row = rows[vertex] ?? IncidencePrefix(base.outgoingEdges(of: vertex).makeIterator())
            // Creating the iterator itself may have been interrupted.
            guard !cancellation.hasRunOut else { return { _ in nil } }
            rows[vertex] = row
            if !incoming && !cancellation.enabled { return row.element }
            return { index in
                let edge = row.element(at: index)
                guard !cancellation.hasRunOut else {
                    if rows[vertex] === row { rows[vertex] = nil }
                    return nil
                }
                return incoming ? edge.map(opposite) : edge
            }
        }
    }
}
