#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension MaxFlowResult where Flow: FixedWidthInteger {
        /// Proves optimality by checking a feasible flow and an equal-capacity separating cut.
        ///
        /// Supply distinct listed terminals and the original nonnegative capacities. Each occurrence
        /// in the edge list contributes capacity. Equal descriptors share a flow and residual entry.
        /// Any minimum cut is accepted. Intermediate sums must fit in the flow type.
        /// - Complexity: O(V + E) expected time and space.
        public func verify<G: IncidenceGraph<Vertex, Edge> & VertexListGraph & EdgeListGraph>(
            in graph: G,
            from source: Vertex,
            to sink: Vertex,
            capacity: CostDefinition<G, Flow>
        ) throws {
            let vertices = Set(graph.vertices())
            guard source != sink, vertices.contains(source), vertices.contains(sink) else { throw VerificationError.invalidTerminals }
            guard sourceSideVertices.contains(source), sinkSideVertices.contains(sink),
                sourceSideVertices.isDisjoint(with: sinkSideVertices), sourceSideVertices.union(sinkSideVertices) == vertices
            else { throw VerificationError.invalidCut }

            var capacities: [Edge: Flow] = [:]
            var crossings: [Edge: Int] = [:]
            var cutCapacity = Flow.zero
            for edge in graph.edges() {
                guard let a = graph.source(of: edge), let b = graph.destination(of: edge), vertices.contains(a), vertices.contains(b)
                else { throw VerificationError.invalidFlow }
                let limit = capacity.costToExplore(edge, graph)
                guard limit >= .zero else { throw VerificationError.invalidCapacity }
                capacities[edge] = try sum(capacities[edge, default: .zero], limit)
                if sourceSideVertices.contains(a), sinkSideVertices.contains(b) {
                    cutCapacity = try sum(cutCapacity, limit)
                    crossings[edge, default: 0] += 1
                }
            }
            if graph.hasRunOut { throw CancellationError() }
            try verifyBalances(in: graph, vertices: vertices, from: source, to: sink, capacities: capacities)
            for edge in minCutEdges { crossings[edge, default: 0] -= 1 }
            guard cutCapacity == flowValue, crossings.values.allSatisfy({ $0 == 0 }) else { throw VerificationError.invalidCut }
        }

        private func verifyBalances(
            in graph: some IncidenceGraph<Vertex, Edge>,
            vertices: Set<Vertex>,
            from source: Vertex,
            to sink: Vertex,
            capacities: [Edge: Flow]
        ) throws {
            guard flowValue >= .zero, edgeFlows.count == capacities.count, residualCapacities.count == capacities.count
            else { throw VerificationError.invalidFlow }
            // Balance the terminals with a fictitious sink-to-source edge. This also handles unsigned flows.
            var incoming = [source: flowValue]
            var outgoing = [sink: flowValue]
            for (edge, limit) in capacities {
                guard let a = graph.source(of: edge), let b = graph.destination(of: edge), let sent = edgeFlows[edge]
                else { throw VerificationError.invalidFlow }
                guard sent >= .zero, sent <= limit, residualCapacities[edge] == limit - sent else { throw VerificationError.invalidCapacity }
                outgoing[a] = try sum(outgoing[a, default: .zero], sent)
                incoming[b] = try sum(incoming[b, default: .zero], sent)
            }
            for vertex in vertices where incoming[vertex, default: .zero] != outgoing[vertex, default: .zero] {
                throw VerificationError.invalidFlow
            }
        }

        private func sum(_ lhs: Flow, _ rhs: Flow) throws -> Flow {
            let (total, overflow) = lhs.addingReportingOverflow(rhs)
            guard !overflow else { throw VerificationError.overflow }
            return total
        }
    }
#endif
