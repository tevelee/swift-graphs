#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllPairsShortestPaths {
        @usableFromInline
        typealias CapturedArc = (source: Int, edge: (original: Edge, cost: Weight), destination: Int)

        // Rebuild a source row when rounding invalidates a settlement or a
        // combined subpath. The caller has already captured all incidences.
        @inlinable
        static func recomputedRow(
            from source: Int,
            vertices: [Vertex],
            along arcs: [CapturedArc],
            cancellation: GraphCancellation,
            negativeCycle: () -> Void = {},
            emit: (Int, Cost<Weight>) -> Void = { _, _ in }
        ) -> Row? {
            guard !cancellation.hasRunOut else { return nil }
            var labels = RelaxationLabels<Weight>(vertexCount: vertices.count, sources: CollectionOfOne(source))
            guard labels.settle(from: CollectionOfOne(source), along: arcs, cancellation: cancellation) else {
                if !cancellation.hasRunOut { negativeCycle() }
                return nil
            }

            var predecessors: [Vertex: Edge?] = [:]
            var distances = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
            for i in vertices.indices {
                guard !cancellation.hasRunOut else { return nil }
                let cost = labels.cost(of: i)
                if labels.arrivals[i] >= 0 {
                    predecessors[vertices[i]] = arcs[labels.arrivals[i]].edge.original
                    guard !cancellation.hasRunOut else { return nil }
                }
                distances[vertices[i]] = cost
                guard !cancellation.hasRunOut else { return nil }
                emit(i, cost)
            }
            return cancellation.hasRunOut ? nil : (distances, predecessors)
        }
    }

    extension RelaxationLabels {
        /// Relaxes captured arcs.
        /// - Returns: `false` for a reachable negative cycle or a cancelled task.
        @inlinable
        mutating func settle<Edge>(
            from sources: some Sequence<Int>,
            along arcs: [(source: Int, edge: (original: Edge, cost: Weight), destination: Int)],
            cancellation: GraphCancellation
        ) -> Bool {
            let outcome = relax(cancellation: cancellation, vertexCount: distances.count, along: arcs, weight: { $0.cost })
            guard !cancellation.hasRunOut else { return false }
            switch outcome {
                case .settled: return true
                case .negativeCycle: return false
                case .checkExactly(_, let repairRoutes):
                    let weighed = arcs.map { (source: $0.source, weight: $0.edge.cost, destination: $0.destination) }
                    guard case .arrivals = untangle(from: sources, along: weighed, repairRoutes: repairRoutes, cancellation: cancellation) else { return false }
                    return true
            }
        }
    }
#endif
