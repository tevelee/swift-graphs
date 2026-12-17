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
    private let selected: OrderedSet<VertexDescriptor>
    private let isNested: Bool

    internal init(base: Base, selected: OrderedSet<VertexDescriptor>) {
        self.base = base
        self.selected = selected
        isNested = base is any SelectedEndpoints
    }

    private var view: FilteredGraphView<Base> {
        base.filterVertices(where: selected.contains)
    }

    /// Whether a vertex belongs to the selection, in expected O(1) time.
    public func contains(vertex: VertexDescriptor) -> Bool { selected.contains(vertex) }

    /// The distinct selected vertices in first-occurrence order.
    public func vertices() -> [VertexDescriptor] { selected.elements }

    /// The number of selected vertices, including isolates.
    public var vertexCount: Int { selected.count }

    /// The outgoing incidences whose destinations also belong to the selection.
    public func outgoingEdges(of vertex: VertexDescriptor) -> FilteredGraphView<Base>.OutgoingEdges {
        view.outgoingEdges(of: vertex)
    }

    /// Counts retained outgoing incidences by scanning the base row.
    public func outDegree(of vertex: VertexDescriptor) -> Int { view.outDegree(of: vertex) }

    /// Resolve both endpoints together. Asking the previous selection for
    /// source and destination separately doubles its work at every level.
    fileprivate func endpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)? {
        guard isNested, let nested = base as? any SelectedEndpoints else {
            guard let source = base.source(of: edge), selected.contains(source),
                let destination = base.destination(of: edge), selected.contains(destination)
            else { return nil }
            return (source, destination)
        }
        func resolve<G: SelectedEndpoints>(_ graph: G) -> (VertexDescriptor, VertexDescriptor)? {
            guard let descriptor = edge as? G.EdgeDescriptor else { return nil }
            return graph.endpoints(of: descriptor) as? (VertexDescriptor, VertexDescriptor)
        }
        guard let (source, destination) = resolve(nested), selected.contains(source), selected.contains(destination) else { return nil }
        return (source, destination)
    }

    /// The source of a retained edge, or nil if either endpoint is outside.
    public func source(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.source }

    /// The destination of a retained edge, or nil if either endpoint is outside.
    public func destination(of edge: EdgeDescriptor) -> VertexDescriptor? { endpoints(of: edge)?.destination }

    /// Lifts a cost that needs the original graph, including its excluded edges.
    public func costFromBase<Cost>(_ cost: CostDefinition<Base, Cost>) -> CostDefinition<Self, Cost> {
        cost.lifted { $0.base }
    }

    /// The outgoing cut, in selection order and then base row order.
    ///
    /// Each returned incidence starts inside the selection and ends outside it.
    /// On a symmetric undirected graph each crossing edge appears once.
    /// Use `base.destination(of:)` to read the outside endpoint.
    public func edgesLeaving() -> some Sequence<EdgeDescriptor> {
        selected.lazy.flatMap { vertex in
            base.outgoingEdges(of: vertex).lazy.filter { edge in
                guard let destination = base.destination(of: edge) else { return false }
                return !selected.contains(destination)
            }
        }
    }
}

private protocol SelectedEndpoints: IncidenceGraph {
    func endpoints(of edge: EdgeDescriptor) -> (source: VertexDescriptor, destination: VertexDescriptor)?
}

extension InducedSubgraph: SelectedEndpoints {}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Selects distinct vertices in first-occurrence order and all internal edges.
    ///
    /// A finite vertex list, when available, excludes descriptors absent from
    /// this graph. For a graph without a list, supply only valid descriptors.
    /// The input is consumed once. No incidence rows are needed for construction.
    ///
    /// - Complexity: For k inputs, expected O(k) time and space plus at most
    ///   one pass over the base vertex list. Stops scanning once all are found.
    public func induced(by vertices: some Sequence<VertexDescriptor>) -> InducedSubgraph<Self> {
        var selected = OrderedSet<VertexDescriptor>()
        for vertex in vertices {
            if hasRunOut { break }
            selected.append(vertex)
        }
        if !selected.isEmpty, let listed = self as? any VertexListGraph {
            // Open the existential so generic incidence-only callers also
            // respect an existing selection on the immediate base.
            func intersect<G: VertexListGraph>(_ graph: G) {
                var missing = Set(selected)
                for vertex in graph.vertices() {
                    if hasRunOut { break }
                    if let descriptor = vertex as? VertexDescriptor {
                        missing.remove(descriptor)
                        if missing.isEmpty { return }
                    }
                }
                selected.removeAll(where: missing.contains)
            }
            intersect(listed)
        }
        return InducedSubgraph(base: self, selected: selected)
    }
}

extension InducedSubgraph: BidirectionalGraph where Base: BidirectionalGraph {
    /// The incoming incidences whose sources also belong to the selection.
    public func incomingEdges(of vertex: VertexDescriptor) -> some Sequence<EdgeDescriptor> {
        view.incomingEdges(of: vertex)
    }

    /// Counts retained incoming incidences by scanning the base row.
    public func inDegree(of vertex: VertexDescriptor) -> Int { view.inDegree(of: vertex) }

    /// The incoming cut, in selection order and then base row order.
    ///
    /// Each returned incidence starts outside the selection and ends inside.
    /// Use `base.source(of:)` to read the outside endpoint.
    public func edgesEntering() -> some Sequence<EdgeDescriptor> {
        selected.lazy.flatMap { vertex in
            base.incomingEdges(of: vertex).lazy.filter { edge in
                guard let source = base.source(of: edge) else { return false }
                return !selected.contains(source)
            }
        }
    }
}

extension InducedSubgraph: EdgeListGraph {
    /// A fresh scan of the selected rows, retaining each symmetric edge once.
    public struct Edges: Sequence {
        fileprivate let graph: InducedSubgraph

        /// Starts an independent scan in selected vertex order.
        public func makeIterator() -> Iterator { Iterator(graph) }

        /// Visits internal edges without materializing the full edge list.
        public struct Iterator: IteratorProtocol {
            private let graph: InducedSubgraph
            private var vertices: IndexingIterator<[VertexDescriptor]>
            private var row: FilteredGraphView<Base>.OutgoingEdges.Iterator?
            private let accept: ((EdgeDescriptor) -> Bool)?

            fileprivate init(_ graph: InducedSubgraph) {
                self.graph = graph
                vertices = graph.vertices().makeIterator()
                accept = graph.unusedUndirectedEdgeFilter()
            }

            /// Returns the next visible edge in base incidence order.
            public mutating func next() -> EdgeDescriptor? {
                while !graph.hasRunOut {
                    if let edge = row?.next() {
                        if accept?(edge) ?? true { return edge }
                    } else {
                        guard let vertex = vertices.next() else { return nil }
                        row = graph.outgoingEdges(of: vertex).makeIterator()
                    }
                }
                return nil
            }
        }
    }

    /// Scans selected rows in vertex order. The first incidence represents
    /// each undirected edge, including a loop. Directed edges keep multiplicity.
    public func edges() -> Edges { Edges(graph: self) }

    /// Counts internal edges by scanning the selected incidence rows.
    public var edgeCount: Int { edges().count }
}

extension InducedSubgraph: UndirectedIncidenceGraph where Base: UndirectedIncidenceGraph {
    /// Preserves the original edge identity in both orientations.
    public func edgeIdentity(of edge: EdgeDescriptor) -> Base.EdgeIdentity { base.edgeIdentity(of: edge) }

    /// Whether every internal edge retains both incidences. Restriction can
    /// remove all single incidences of an asymmetric base, restoring symmetry.
    public var exposesBothIncidences: Bool {
        if base.exposesBothIncidences { return true }
        var unpaired = Set<Base.EdgeIdentity>()
        for vertex in selected {
            if hasRunOut { return false }
            for edge in outgoingEdges(of: vertex) {
                let identity = edgeIdentity(of: edge)
                if unpaired.remove(identity) == nil { unpaired.insert(identity) }
            }
        }
        return unpaired.isEmpty
    }
}

extension InducedSubgraph: VertexPropertyGraph where Base: VertexPropertyGraph {
    /// Reads the original vertex properties.
    public subscript(vertex: VertexDescriptor) -> Base.VertexProperties { base[vertex] }
}

extension InducedSubgraph: EdgePropertyGraph where Base: EdgePropertyGraph {
    /// Reads the original edge properties.
    public subscript(edge: EdgeDescriptor) -> Base.EdgeProperties { base[edge] }
}

extension InducedSubgraph: PropertyGraph where Base: VertexPropertyGraph & EdgePropertyGraph {}

extension InducedSubgraph: EdgeValuedGraph where Base: EdgeValuedGraph {
    /// Reads the original edge payload.
    @_disfavoredOverload public subscript(edge: EdgeDescriptor) -> Base.Payload { base[edge] }
}

extension InducedSubgraph: BipartiteGraph where Base: BipartiteGraph {
    /// Lists selected left vertices in selection order, including isolates.
    public func leftPartition() -> LazyFilterSequence<[VertexDescriptor]> {
        vertices().lazy.filter { base.partition(of: $0) == .left }
    }

    /// Lists selected right vertices in selection order, including isolates.
    public func rightPartition() -> LazyFilterSequence<[VertexDescriptor]> {
        vertices().lazy.filter { base.partition(of: $0) == .right }
    }

    /// The original partition of a selected vertex, or nil if it is absent.
    public func partition(of vertex: VertexDescriptor) -> BipartitePartition? {
        selected.contains(vertex) ? base.partition(of: vertex) : nil
    }
}

extension InducedSubgraph: DirectedAcyclicGraph where Base: DirectedAcyclicGraph {}

extension InducedSubgraph: TopologicallyOrderedGraph where Base: TopologicallyOrderedGraph {
    /// The base order restricted to selected vertices. This may differ from
    /// the order returned by `vertices()`.
    public var topologicalOrder: LazyFilterSequence<Base.TopologicalOrder> { view.topologicalOrder }
}

extension InducedSubgraph: TaskCancellableGraph where Base: TaskCancellableGraph {}
extension InducedSubgraph: Sendable where Base: Sendable, VertexDescriptor: Sendable {}

extension InducedSubgraph: BinaryIncidenceGraph where Base: BinaryIncidenceGraph {
    /// The retained left edge, if present.
    public func leftEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.leftEdge(of: vertex) }

    /// The retained right edge, if present.
    public func rightEdge(of vertex: VertexDescriptor) -> EdgeDescriptor? { view.rightEdge(of: vertex) }
}
