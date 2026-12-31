extension MaximumFlowResult {
    /// One positive-capacity arc in the residual network.
    /// An arc can cross tasks when its original edge and capacity can.
    public struct ResidualArc {
        /// Original edge represented by this arc.
        public let original: Edge
        /// Whether this arc allows undoing flow.
        public let isReverse: Bool
        /// Amount that may still be sent along this arc.
        public let capacity: Flow

        @inlinable
        init(original: Edge, isReverse: Bool, capacity: Flow) {
            self.original = original
            self.isReverse = isReverse
            self.capacity = capacity
        }
    }
    /// Materializes the residual network from the same graph used for the flow computation.
    /// Flows aggregate equal descriptors, so each descriptor contributes at most one arc per direction.
    /// An undirected edge has a descriptor for each direction, and both contribute.
    ///
    /// The graph supplies endpoints. Built-in strategies keep the input order
    /// without reopening either listing. A manually constructed result uses
    /// the order of any lists the graph provides. For missing lists, it uses
    /// the saved partitions or edge maps in unspecified order.
    /// This operation does not verify the saved flow.
    @inlinable
    public func residualGraph<G: IncidenceGraph<Vertex, Edge>>(
        in graph: G
    )
        -> KeyedGraph<Vertex, NoValue, ResidualArc>
    {
        let cancellation = GraphCancellation(G.self)
        var result = KeyedGraph<Vertex, NoValue, ResidualArc>()
        func addVertex(_ vertex: Vertex) { result.addVertex(vertex) }
        func addVertices<List: VertexListGraph>(_ list: List) -> Bool {
            guard let visit = addVertex as? (List.VertexDescriptor) -> Void else { return false }
            cancellation.forEach(list.vertices(), visit)
            return true
        }
        if let inputOrder {
            cancellation.forEach(inputOrder.vertices, addVertex)
        } else if (graph as? any VertexListGraph).map({ addVertices($0) }) != true {
            cancellation.forEach(sourceSideVertices, addVertex)
            cancellation.forEach(sinkSideVertices, addVertex)
        }
        guard !cancellation.hasRunOut else { return .init() }
        // Avoid rehashing earlier edges if inserting a descriptor cancels the task.
        var seen = Set<Edge>(minimumCapacity: edgeFlows.count)
        func add(_ edge: Edge) {
            guard seen.insert(edge).inserted, !cancellation.hasRunOut,
                let a = graph.source(of: edge), !cancellation.hasRunOut,
                let b = graph.destination(of: edge), !cancellation.hasRunOut,
                let remaining = cancellation.checkedRead(residualCapacity(of: edge)),
                let sent = cancellation.checkedRead(flow(through: edge))
            else { return }
            if cancellation.checkedRead(remaining > .zero) == true {
                result.addEdge(from: a, to: b, value: .init(original: edge, isReverse: false, capacity: remaining))
            }
            if cancellation.checkedRead(sent > .zero) == true {
                result.addEdge(from: b, to: a, value: .init(original: edge, isReverse: true, capacity: sent))
            }
        }
        forEachFlowEdge(in: graph, preservingOccurrences: false, add)
        return cancellation.hasRunOut ? .init() : result
    }

    /// Returns the original edges with zero residual capacity.
    ///
    /// Built-in strategies keep every occurrence in solve order without reopening the input.
    /// For a manually constructed result, supply the original graph. An edge list gives
    /// the stored order, followed on undirected graphs by the opposite non-loop orientations.
    /// With only a vertex list and outgoing rows, each distinct vertex contributes its row
    /// in listing order. Both forms preserve repeated edges.
    ///
    /// Without either listing, only the saved residual capacities are available. Each
    /// saturated descriptor then appears once, in unspecified order. This does not verify the flow.
    @inlinable
    public func saturatedEdges<G: Graph<Vertex, Edge>>(in graph: G) -> [Edge] {
        let cancellation = GraphCancellation(G.self)
        var saturated: [Edge] = []
        forEachFlowEdge(in: graph, preservingOccurrences: true) { edge in
            guard let remaining = self.residualCapacities[edge], !cancellation.hasRunOut else { return }
            if remaining == .zero { saturated.append(edge) }
        }
        return cancellation.hasRunOut ? [] : saturated
    }

    @usableFromInline
    func forEachFlowEdge<G: Graph<Vertex, Edge>>(
        in graph: G,
        preservingOccurrences: Bool,
        _ visit: @escaping (Edge) -> Void
    ) {
        let cancellation = GraphCancellation(G.self)
        guard !cancellation.hasRunOut else { return }
        if let inputOrder {
            cancellation.forEach(inputOrder.edges, visit)
            return
        }
        func visitListed<List: EdgeListGraph>(_ list: List) -> Bool {
            guard let read = visit as? (List.EdgeDescriptor) -> Void else { return false }
            if let both = list.listedFlowOrientations() {
                cancellation.forEach(both, read)
            } else {
                cancellation.forEach(list.edges(), read)
            }
            return true
        }
        if let list = graph as? any EdgeListGraph, visitListed(list) { return }
        if preservingOccurrences {
            if let rows = FlowRows(base: graph, visit: visit) as? any FlowRowScan {
                rows.scan()
                return
            }
        } else {
            // The residual graph deduplicates the two maps and never needs to open a row.
            cancellation.forEach(edgeFlows.keys, visit)
        }
        cancellation.forEach(residualCapacities.keys, visit)
    }

    /// The saved source-to-sink minimum cut, with the source in partition A.
    /// The weight is the total flow. Reading the cut takes O(1) time and shares its membership index.
    @inlinable
    public var minimumCut: MinimumCutResult<Vertex, Edge, Flow> {
        .init(cutWeight: flowValue, partitionA: sourceSideVertices, partitionB: sinkSideVertices, cutEdges: cutEdges, counts: cutEdgeCounts)
    }
}

extension MaximumFlowResult.ResidualArc: Sendable where Edge: Sendable, Flow: Sendable {}

extension EdgeListGraph {
    @usableFromInline
    func listedFlowOrientations() -> [EdgeDescriptor]? {
        let undirected = FlowEdgeList(base: self) as? any UndirectedFlowEdges
        return undirected?.orientations() as? [EdgeDescriptor]
    }
}

// Recover the graph's undirected capability even through a generic EdgeListGraph caller.
private struct FlowEdgeList<Base: EdgeListGraph> {
    let base: Base
}

private protocol UndirectedFlowEdges {
    associatedtype Edge
    func orientations() -> [Edge]?
}

extension FlowEdgeList: UndirectedFlowEdges where Base: UndirectedIncidenceGraph, Base.VertexDescriptor: Hashable {
    func orientations() -> [Base.EdgeDescriptor]? { base.edgesInBothDirections() }
}

// Keep the descriptor types when the caller only exposes Graph.
private struct FlowRows<Base: Graph> {
    let base: Base
    let visit: (Base.EdgeDescriptor) -> Void
}

private protocol FlowRowScan {
    func scan()
}

extension FlowRows: FlowRowScan where Base: IncidenceGraph & VertexListGraph, Base.VertexDescriptor: Hashable {
    func scan() {
        let cancellation = GraphCancellation(Base.self)
        let acceptLoop = base.unusedUndirectedEdgeFilter()
        var seen: Set<Base.VertexDescriptor> = []
        cancellation.forEach(base.vertices()) { vertex in
            guard seen.insert(vertex).inserted else { return }
            cancellation.forEach(base.outgoingEdges(of: vertex)) { edge in
                // Non-loop edges contribute both directions. A loop has two incidences in one row.
                if let acceptLoop {
                    guard let end = base.destination(of: edge), !cancellation.hasRunOut else { return }
                    let loop = end == vertex
                    guard !cancellation.hasRunOut, !loop || acceptLoop(edge), !cancellation.hasRunOut else { return }
                }
                visit(edge)
            }
        }
    }
}
