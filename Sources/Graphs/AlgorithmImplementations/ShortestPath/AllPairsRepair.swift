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
            var labels = RelaxationLabels<Int, Weight>()
            for i in vertices.indices {
                guard !cancellation.hasRunOut else { return nil }
                labels.costs[i] = i == source ? .finite(.zero) : .infinite
            }
            guard let parents = labels.settle(from: CollectionOfOne(source), vertexCount: vertices.count, along: arcs, cancellation: cancellation) else {
                if !cancellation.hasRunOut { negativeCycle() }
                return nil
            }

            var predecessors: [Vertex: Edge?] = [:]
            var distances = [Vertex: Cost<Weight>](minimumCapacity: vertices.count)
            for i in vertices.indices {
                guard !cancellation.hasRunOut, let cost = labels.costs[i] else { return nil }
                if let index = parents[i] {
                    predecessors[vertices[i]] = arcs[index].edge.original
                    guard !cancellation.hasRunOut else { return nil }
                }
                distances[vertices[i]] = cost
                guard !cancellation.hasRunOut else { return nil }
                emit(i, cost)
            }
            return cancellation.hasRunOut ? nil : (distances, predecessors)
        }
    }

    extension RelaxationLabels where Vertex == Int {
        /// Relaxes captured arcs and returns the last one on the route to each vertex.
        /// - Returns: `nil` for a reachable negative cycle or a cancelled task.
        @inlinable
        mutating func settle<Edge>(
            from sources: some Sequence<Int>,
            vertexCount: Int,
            along arcs: [(source: Int, edge: (original: Edge, cost: Weight), destination: Int)],
            cancellation: GraphCancellation
        ) -> [Int?]? {
            var arrivals = [Int?](repeating: nil, count: vertexCount)
            var indexed: [(source: Int, edge: Int, destination: Int)] = []
            for (index, arc) in arcs.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                indexed.append((arc.source, index, arc.destination))
            }
            let outcome = relax(
                cancellation: cancellation,
                vertexCount: vertexCount,
                along: indexed,
                weight: { arcs[$0].edge.cost },
                relaxed: { index, target, _ in arrivals[target] = index },
                hasPredecessorCycle: {
                    Self.predecessorCycle(among: 0 ..< vertexCount, cancellation: cancellation) { arrivals[$0].map { arcs[$0].source } } != nil
                }
            )
            guard !cancellation.hasRunOut else { return nil }
            switch outcome {
                case .settled: return arrivals
                case .negativeCycle: return nil
                case .tangled:
                    let weighed = arcs.map { (source: $0.source, weight: $0.edge.cost, destination: $0.destination) }
                    guard case .arrivals(let routes) = untangle(from: sources, along: weighed, cancellation: cancellation) else { return nil }
                    arrivals = .init(repeating: nil, count: vertexCount)
                    for (vertex, arc) in routes { arrivals[vertex] = arc }
                    return arrivals
            }
        }
    }
#endif
