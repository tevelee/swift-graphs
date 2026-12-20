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
            var parents = [Int?](repeating: nil, count: vertices.count)
            var indexed: [(source: Int, edge: Int, destination: Int)] = []
            for (index, arc) in arcs.enumerated() {
                guard !cancellation.hasRunOut else { return nil }
                indexed.append((arc.source, index, arc.destination))
            }
            for i in vertices.indices {
                guard !cancellation.hasRunOut else { return nil }
                labels.costs[i] = i == source ? .finite(.zero) : .infinite
            }
            let cycle = labels.relax(
                cancellation: cancellation,
                vertexCount: vertices.count,
                along: indexed,
                weight: { arcs[$0].edge.cost },
                relaxed: { index, target, _ in parents[target] = index }
            )
            guard !cancellation.hasRunOut else { return nil }
            if cycle != nil {
                negativeCycle()
                return nil
            }

            // After a large prefix, rounding can make a positive cycle improve
            // a label once and then stabilize. Convergence alone does not prove
            // that the predecessor chain reaches the source.
            var marks = [Int?](repeating: nil, count: vertices.count)
            for vertex in vertices.indices where marks[vertex] == nil {
                var current = vertex
                while marks[current] == nil, let index = parents[current] {
                    guard !cancellation.hasRunOut else { return nil }
                    marks[current] = vertex
                    current = arcs[index].source
                }
                if marks[current] == vertex {
                    guard rebuildAcyclicRow(from: source, along: arcs, cancellation: cancellation, labels: &labels, parents: &parents) else { return nil }
                    break
                }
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

        // Only a converged but cyclic row needs the extra predecessor walks.
        // Recompute downstream labels too, since they may include the cycle.
        private static func rebuildAcyclicRow(
            from source: Int,
            along arcs: [CapturedArc],
            cancellation: GraphCancellation,
            labels: inout RelaxationLabels<Int, Weight>,
            parents: inout [Int?]
        ) -> Bool {
            labels = .init()
            for i in parents.indices {
                guard !cancellation.hasRunOut else { return false }
                parents[i] = nil
                labels.costs[i] = i == source ? .finite(.zero) : .infinite
            }
            for _ in 1 ..< parents.count {
                var changed = false
                for (index, arc) in arcs.enumerated() {
                    guard !cancellation.hasRunOut else { return false }
                    guard let cost = labels.improvement(from: arc.source, to: arc.destination, weight: arc.edge.cost) else { continue }
                    var current = arc.source
                    while current != arc.destination, let parent = parents[current] {
                        guard !cancellation.hasRunOut else { return false }
                        current = arcs[parent].source
                    }
                    guard current != arc.destination else { continue }
                    labels.record(cost, at: arc.destination)
                    parents[arc.destination] = index
                    changed = true
                }
                if !changed { break }
            }
            return !cancellation.hasRunOut
        }
    }
#endif
