extension MaximumFlowResult where Flow: FixedWidthInteger {
    /// Proves optimality by checking a feasible flow and an equal-capacity separating cut.
    ///
    /// Supply distinct listed terminals and the original nonnegative capacities.
    /// Each occurrence in the edge list contributes capacity. Without an edge list,
    /// verification reads one outgoing row per distinct vertex, including isolates.
    /// Undirected edges contribute in both directions. A loop contributes once,
    /// using the first incidence of each pair when no edge list is available.
    /// Only one direction of an undirected edge may carry positive flow.
    /// Equal descriptors share a flow and residual entry.
    /// Any minimum cut is accepted. Intermediate sums must fit in the flow type.
    /// - Complexity: O(V + E) expected time and space with linear traversal.
    @inlinable
    public func verify<G: IncidenceGraph<Vertex, Edge> & VertexListGraph>(
        in graph: G,
        from source: Vertex,
        to sink: Vertex,
        capacity: CostDefinition<G, Flow>
    ) throws {
        let cancellation = GraphCancellation(G.self)
        try cancellation.checking {
            try verifyFlow(in: graph, from: source, to: sink, capacity: capacity, cancellation: cancellation)
        }
    }

    @inlinable
    func verifyFlow<G: IncidenceGraph<Vertex, Edge> & VertexListGraph>(
        in graph: G,
        from source: Vertex,
        to sink: Vertex,
        capacity: CostDefinition<G, Flow>,
        cancellation: GraphCancellation
    ) throws {
        // Check symmetry while the filtered view can still retain a single-pass
        // vertex listing. A split pair makes every loop incidence independent.
        let acceptLoop = graph.unusedUndirectedEdgeFilter()
        try cancellation.check()
        let vertices = Set(graph.vertices())
        try cancellation.check()
        guard source != sink, vertices.contains(source), vertices.contains(sink) else { throw VerificationError.invalidTerminals }
        guard sourceSideVertices.contains(source), sinkSideVertices.contains(sink),
            sourceSideVertices.isDisjoint(with: sinkSideVertices), sourceSideVertices.union(sinkSideVertices) == vertices
        else { throw VerificationError.invalidCut }

        func readEndpoints(_ edge: Edge) throws -> Arc {
            try cancellation.check()
            let a = graph.source(of: edge)
            try cancellation.check()
            guard let a else { throw VerificationError.invalidFlow }
            let b = graph.destination(of: edge)
            try cancellation.check()
            guard let b, vertices.contains(a), vertices.contains(b) else { throw VerificationError.invalidFlow }
            return (a, b, .zero, 0)
        }

        var arcs: [Edge: Arc] = [:]
        var cutCapacity = Flow.zero
        var crossingCount = 0
        func read(_ edge: Edge, from vertex: Vertex? = nil, acceptingLoop: ((Edge) -> Bool)? = nil) throws {
            var arc = try arcs[edge] ?? readEndpoints(edge)
            try cancellation.check()
            if let vertex {
                guard vertex == arc.source else { throw VerificationError.invalidFlow }
                try cancellation.check()
                if let acceptingLoop, vertex == arc.destination, !acceptingLoop(edge) { return }
                try cancellation.check()
            }
            let limit = capacity.costToExplore(edge, graph)
            try cancellation.check()
            guard limit >= .zero else { throw VerificationError.invalidCapacity }
            arc.capacity = try sum(arc.capacity, limit)
            if sourceSideVertices.contains(arc.source), sinkSideVertices.contains(arc.destination) {
                cutCapacity = try sum(cutCapacity, limit)
                arc.crossings += 1
                crossingCount += 1
            }
            arcs[edge] = arc
        }

        func verifyDirections<U: UndirectedIncidenceGraph>(_ view: U) throws {
            guard let identity = view.edgeIdentity(of:) as? (Edge) -> U.EdgeIdentity else { throw VerificationError.invalidFlow }
            // Use graph descriptors after aggregation. Parallel links can carry flow in opposite directions.
            var origins: [U.EdgeIdentity: Vertex] = [:]
            for (edge, arc) in arcs {
                try cancellation.check()
                let sent = edgeFlows[edge]
                try cancellation.check()
                guard let sent, sent > .zero else { continue }
                let key = identity(edge)
                try cancellation.check()
                if let origin = origins.updateValue(arc.source, forKey: key) {
                    try cancellation.check()
                    guard origin == arc.source else { throw VerificationError.invalidFlow }
                }
            }
        }

        func readList<List: EdgeListGraph>(_ list: List) throws {
            // Recover the concrete descriptor type once, even through a generic caller.
            let visit: (Edge) throws -> Void = { try read($0) }
            guard let consume = visit as? (List.EdgeDescriptor) throws -> Void else { throw VerificationError.invalidFlow }
            if acceptLoop != nil, let both = list.listedFlowOrientations() {
                for edge in both { try consume(edge) }
                if let view = graph as? any UndirectedIncidenceGraph { try verifyDirections(view) }
            } else {
                for edge in list.edges() { try consume(edge) }
            }
        }

        if let list = graph as? any EdgeListGraph {
            try readList(list)
        } else {
            // The rows already include both directions. Only loops need pairing.
            for vertex in vertices {
                try cancellation.check()
                for edge in graph.outgoingEdges(of: vertex) {
                    try cancellation.check()
                    try read(edge, from: vertex, acceptingLoop: acceptLoop)
                }
            }
            if acceptLoop != nil, let view = graph as? any UndirectedIncidenceGraph { try verifyDirections(view) }
        }
        try cancellation.check()
        try verifyBalances(vertices: vertices, from: source, to: sink, arcs: arcs, cancellation: cancellation)

        // Equal lengths and a successful removal for each occurrence prove multiset equality.
        guard cutCapacity == flowValue, crossingCount == cutEdges.count else { throw VerificationError.invalidCut }
        for edge in cutEdges {
            try cancellation.check()
            guard let count = arcs[edge]?.crossings, count > 0 else { throw VerificationError.invalidCut }
            arcs[edge]?.crossings -= 1
        }
    }

    @usableFromInline typealias Arc = (source: Vertex, destination: Vertex, capacity: Flow, crossings: Int)

    @inlinable
    func verifyBalances(
        vertices: Set<Vertex>,
        from source: Vertex,
        to sink: Vertex,
        arcs: [Edge: Arc],
        cancellation: GraphCancellation
    ) throws {
        guard flowValue >= .zero, edgeFlows.count == arcs.count, residualCapacities.count == arcs.count
        else { throw VerificationError.invalidFlow }
        // Balance the terminals with a fictitious sink-to-source edge. This also handles unsigned flows.
        var incoming = [source: flowValue]
        var outgoing = [sink: flowValue]
        for (edge, arc) in arcs {
            try cancellation.check()
            guard let sent = edgeFlows[edge] else { throw VerificationError.invalidFlow }
            guard sent >= .zero, sent <= arc.capacity, residualCapacities[edge] == arc.capacity - sent else { throw VerificationError.invalidCapacity }
            outgoing[arc.source] = try sum(outgoing[arc.source, default: .zero], sent)
            incoming[arc.destination] = try sum(incoming[arc.destination, default: .zero], sent)
        }
        for vertex in vertices {
            try cancellation.check()
            guard incoming[vertex, default: .zero] == outgoing[vertex, default: .zero] else { throw VerificationError.invalidFlow }
        }
        try cancellation.check()
    }

    @inlinable
    func sum(_ lhs: Flow, _ rhs: Flow) throws -> Flow {
        let (total, overflow) = lhs.addingReportingOverflow(rhs)
        guard !overflow else { throw VerificationError.overflow }
        return total
    }
}
