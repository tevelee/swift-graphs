#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    import HeapModule

    /// Finds cheapest augmenting paths with Dijkstra's algorithm, although backward residual arcs have negative costs.
    ///
    /// Each vertex has a potential. The reduced cost of an arc is its cost plus the potential of its source minus the
    /// potential of its destination. It is never negative while the arc has residual capacity. All paths from the
    /// source to the sink shift by the same amount, so the cheapest one stays the cheapest.
    @usableFromInline
    struct ReducedCostSearch<Value: AdditiveArithmetic & Comparable & SignedNumeric> {
        @usableFromInline typealias Distance = RelaxationDistance<Value>

        @usableFromInline
        struct Item: Comparable {
            @usableFromInline let distance: Distance
            @usableFromInline let vertex: Int

            @inlinable
            init(distance: Distance, vertex: Int) {
                self.distance = distance
                self.vertex = vertex
            }

            @inlinable static func < (lhs: Self, rhs: Self) -> Bool { lhs.distance < rhs.distance }
        }

        @usableFromInline let costs: [Distance]
        @usableFromInline var potentials: [Distance]
        @usableFromInline var parents: [Int]
        // A label is valid only with the number of the current search, so a new search clears them all.
        @usableFromInline var labels: [(search: Int, distance: Distance, isSettled: Bool)]
        @usableFromInline var searches = 0
        @usableFromInline var settled: [Int] = []
        @usableFromInline var queue = Heap<Item>()
        /// Vertices no farther from the source than the current one.
        @usableFromInline var nearest: [Int] = []

        /// Starts from the distances of a finished search, or from zero when no cost is negative.
        @inlinable
        init(costs: [Value], vertexCount: Int, distances: [Distance?]) {
            self.costs = costs.map { Distance($0) }
            potentials = distances.isEmpty ? Array(repeating: .zero, count: vertexCount) : distances.map { $0 ?? .zero }
            parents = Array(repeating: -1, count: vertexCount)
            labels = Array(repeating: (0, .zero, false), count: vertexCount)
        }

        @inlinable
        func extending(_ distance: Distance, along arc: Int) -> Distance {
            arc.isMultiple(of: 2) ? distance + costs[arc / 2] : distance - costs[arc / 2]
        }

        /// The cost of a path in the order of its arcs.
        @inlinable
        func cost(of path: [Int]) -> Distance {
            path.reduce(.zero, extending)
        }

        @inlinable
        mutating func cheapestAugmentingPath<Vertex, Edge>(
            in network: ResidualNetwork<Vertex, Edge, Value>
        ) -> (arcs: [Int], bottleneck: Value, unitCost: Distance)? {
            let cancellation = network.cancellation
            searches += 1
            settled.removeAll(keepingCapacity: true)
            nearest.removeAll(keepingCapacity: true)
            queue = Heap()
            labels[network.source] = (searches, .zero, false)
            nearest.append(network.source)

            while let vertex = nearest.popLast() ?? queue.popMin()?.vertex {
                guard !cancellation.hasRunOut else { return nil }
                guard !labels[vertex].isSettled else { continue }
                let distance = labels[vertex].distance
                if vertex == network.sink {
                    // Vertices at the distance of the sink or beyond keep their potential.
                    for vertex in settled { potentials[vertex] += labels[vertex].distance - distance }
                    guard let path = network.augmentingPath(parents: parents) else { return nil }
                    return (path.arcs, path.bottleneck, cost(of: path.arcs))
                }
                labels[vertex].isSettled = true
                settled.append(vertex)
                for position in network.offsets[vertex] ..< network.offsets[vertex + 1] {
                    let arc = network.arcs[position]
                    guard !cancellation.hasRunOut else { return nil }
                    guard network.capacity[arc] > .zero else { continue }
                    let next = network.destination[arc]
                    let isLabeled = labels[next].search == searches
                    guard !isLabeled || !labels[next].isSettled else { continue }
                    let start = potentials[vertex]
                    let end = extending(start, along: arc)
                    let candidate = distance + (end - potentials[next])
                    guard !isLabeled || candidate < labels[next].distance else { continue }
                    labels[next] = (searches, candidate, false)
                    parents[next] = arc
                    if candidate == distance {
                        nearest.append(next)
                    } else {
                        queue.insert(Item(distance: candidate, vertex: next))
                    }
                }
            }
            return nil
        }
    }
#endif
