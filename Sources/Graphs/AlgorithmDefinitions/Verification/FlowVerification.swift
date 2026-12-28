extension MaximumFlowResult where Flow: FixedWidthInteger {
    /// Proves optimality by checking a feasible flow and an equal-capacity separating cut.
    ///
    /// Supply distinct listed terminals and the original nonnegative capacities. Each occurrence
    /// in the edge list contributes capacity, and an undirected edge contributes it in each direction.
    /// Only one direction of an undirected edge may carry positive flow.
    /// Equal descriptors share a flow and residual entry.
    /// Any minimum cut is accepted. Intermediate sums must fit in the flow type.
    /// - Complexity: O(V + E) expected time and space.
    @inlinable
    public func verify<G: IncidenceGraph<Vertex, Edge> & VertexListGraph & EdgeListGraph>(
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
    func verifyFlow<G: IncidenceGraph<Vertex, Edge> & VertexListGraph & EdgeListGraph>(
        in graph: G,
        from source: Vertex,
        to sink: Vertex,
        capacity: CostDefinition<G, Flow>,
        cancellation: GraphCancellation
    ) throws {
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
        func read(_ edge: Edge) throws {
            var arc = try arcs[edge] ?? readEndpoints(edge)
            try cancellation.check()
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
                guard let sent = edgeFlows[edge], sent > .zero else { continue }
                let key = identity(edge)
                try cancellation.check()
                if let origin = origins.updateValue(arc.source, forKey: key), origin != arc.source {
                    throw VerificationError.invalidFlow
                }
            }
        }

        if let both = graph.edgesInBothDirections() {
            for edge in both { try read(edge) }
            if let view = graph as? any UndirectedIncidenceGraph { try verifyDirections(view) }
        } else {
            for edge in graph.edges() { try read(edge) }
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
