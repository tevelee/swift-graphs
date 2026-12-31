extension MaximumFlowResult where Flow: FixedWidthInteger {
    /// Proves optimality by checking a feasible flow and an equal-capacity separating cut.
    ///
    /// Supply distinct listed terminals and the original nonnegative capacities.
    /// Each occurrence in the edge list contributes capacity. Without an edge list,
    /// verification reads one outgoing row per distinct vertex, including isolates.
    /// An unlisted source or an edge in the wrong row stops verification before the destination lookup.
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
        guard source != sink else { throw VerificationError.invalidTerminals }
        try cancellation.check()
        // Check symmetry while the filtered view can still retain a single-pass
        // vertex listing. A split pair makes every loop incidence independent.
        let acceptLoop = graph.unusedUndirectedEdgeFilter()
        try cancellation.check()
        let vertices = Set(graph.vertices())
        try cancellation.check()

        func contains(_ vertex: Vertex, in set: Set<Vertex>) throws -> Bool {
            let present = set.contains(vertex)
            try cancellation.check()
            return present
        }

        guard try contains(source, in: vertices), try contains(sink, in: vertices) else { throw VerificationError.invalidTerminals }
        guard sourceSideVertices.count == vertices.count - sinkSideVertices.count,
            try contains(source, in: sourceSideVertices), try contains(sink, in: sinkSideVertices)
        else { throw VerificationError.invalidCut }

        // Every listed vertex needs exactly one side. The count above rules out extra vertices.
        for vertex in vertices {
            guard try contains(vertex, in: sourceSideVertices) != contains(vertex, in: sinkSideVertices) else {
                throw VerificationError.invalidCut
            }
        }

        var arcs: [Edge: Arc] = [:]
        func readArc(_ edge: Edge, from vertex: Vertex?) throws -> Arc {
            if let cached = arcs[edge] {
                try cancellation.check()
                if let vertex, vertex != cached.source { throw VerificationError.invalidFlow }
                return cached
            }
            try cancellation.check()
            let a = graph.source(of: edge)
            try cancellation.check()
            guard let a else { throw VerificationError.invalidFlow }
            // Outgoing rows are opened only for listed vertices.
            if let vertex {
                guard a == vertex else { throw VerificationError.invalidFlow }
            } else {
                guard vertices.contains(a) else { throw VerificationError.invalidFlow }
            }
            try cancellation.check()
            let b = graph.destination(of: edge)
            try cancellation.check()
            guard let b, try contains(b, in: vertices) else { throw VerificationError.invalidFlow }
            return (a, b, .zero, 0)
        }

        var cutCapacity = Flow.zero
        var crossingCount = 0
        func add(_ edge: Edge, to existing: Arc) throws {
            var arc = existing
            try cancellation.check()
            let limit = capacity.costToExplore(edge, graph)
            try cancellation.check()
            guard limit >= .zero else { throw VerificationError.invalidCapacity }
            arc.capacity = try sum(arc.capacity, limit)
            if try contains(arc.source, in: sourceSideVertices), try contains(arc.destination, in: sinkSideVertices) {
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
            // Validate each listed source before looking up its destination.
            // Only validated non-loops need a second orientation.
            var links: [Edge] = []
            let visit: (Edge) throws -> Void = { edge in
                let arc = try readArc(edge, from: nil)
                try add(edge, to: arc)
                try cancellation.check()
                if acceptLoop != nil, arc.source != arc.destination { links.append(edge) }
                try cancellation.check()
            }
            guard let consume = visit as? (List.EdgeDescriptor) throws -> Void else { throw VerificationError.invalidFlow }
            for edge in list.edges() { try consume(edge) }
            try cancellation.check()
            guard !links.isEmpty else { return }
            for opposite in graph.membershipDescriptors(for: links).dropFirst(links.count) {
                try cancellation.check()
                try add(opposite, to: readArc(opposite, from: nil))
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
                    let arc = try readArc(edge, from: vertex)
                    try cancellation.check()
                    if let acceptLoop, arc.source == arc.destination {
                        try cancellation.check()
                        let first = acceptLoop(edge)
                        try cancellation.check()
                        if !first { continue }
                    }
                    try add(edge, to: arc)
                }
            }
        }
        try cancellation.check()
        if acceptLoop != nil, let view = graph as? any UndirectedIncidenceGraph { try verifyDirections(view) }
        try cancellation.check()
        try verifyBalances(vertices: vertices, from: source, to: sink, arcs: arcs, cancellation: cancellation)

        // Equal lengths and a successful removal for each occurrence prove multiset equality.
        guard cutCapacity == flowValue, crossingCount == cutEdges.count else { throw VerificationError.invalidCut }
        for edge in cutEdges {
            try cancellation.check()
            guard let index = arcs.index(forKey: edge), arcs.values[index].crossings > 0 else { throw VerificationError.invalidCut }
            try cancellation.check()
            arcs.values[index].crossings -= 1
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
        try cancellation.check()
        var outgoing = [sink: flowValue]

        func add(_ sent: Flow, to total: inout Flow) throws {
            total = try sum(total, sent)
        }

        for (edge, arc) in arcs {
            try cancellation.check()
            guard let sent = edgeFlows[edge] else { throw VerificationError.invalidFlow }
            try cancellation.check()
            guard sent >= .zero, sent <= arc.capacity, residualCapacities[edge] == arc.capacity - sent else { throw VerificationError.invalidCapacity }
            try cancellation.check()
            try add(sent, to: &outgoing[arc.source, default: .zero])
            try cancellation.check()
            try add(sent, to: &incoming[arc.destination, default: .zero])
        }
        for vertex in vertices {
            try cancellation.check()
            let received = incoming[vertex, default: .zero]
            try cancellation.check()
            guard received == outgoing[vertex, default: .zero] else { throw VerificationError.invalidFlow }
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
