#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension AllPairsShortestPaths {
        @usableFromInline
        typealias CapturedArc = (source: Int, edge: (original: Edge, cost: Weight), destination: Int)

        // Rebuild a source row when rounding invalidates a settlement or a
        // combined subpath. The caller has already captured all incidences.
        @usableFromInline
        static func recomputedRow(
            from source: Int,
            vertices: [Vertex],
            along arcs: [CapturedArc],
            cancellation: GraphCancellation,
            negativeCycle: () -> Void = {},
            emit: (Int, Cost<Weight>) -> Void = { _, _ in }
        ) -> Row? {
            var labels = RelaxationLabels<Int, Weight>()
            for i in vertices.indices {
                guard !cancellation.hasRunOut else { return nil }
                labels.costs[i] = i == source ? .finite(.zero) : .infinite
            }
            var predecessors: [Vertex: Edge?] = [:]
            let cycle = labels.relax(
                cancellation: cancellation,
                vertexCount: vertices.count,
                along: arcs,
                weight: { $0.cost },
                relaxed: { arc, target, _ in predecessors[vertices[target]] = arc.original }
            )
            guard !cancellation.hasRunOut else { return nil }
            if cycle != nil {
                negativeCycle()
                return nil
            }

            var distances = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
            for i in vertices.indices {
                guard !cancellation.hasRunOut, let cost = labels.costs[i] else { return nil }
                distances[vertices[i]] = cost
                guard !cancellation.hasRunOut else { return nil }
                emit(i, cost)
            }
            return cancellation.hasRunOut ? nil : (distances, predecessors)
        }
    }
#endif
