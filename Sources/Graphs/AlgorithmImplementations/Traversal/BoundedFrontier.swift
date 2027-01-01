#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import DequeModule

    /// A circular buffer of distance buckets. Binary costs need only the two ends of a deque.
    @usableFromInline
    struct BoundedFrontier<Vertex>: DistanceFrontier {
        @usableFromInline let cancellation: GraphCancellation
        @usableFromInline let maximum: Int
        @usableFromInline var buckets: [[Vertex]]
        @usableFromInline var binary: Deque<(Vertex, Int)> = emptyQueue()
        @usableFromInline var pending = 0
        @usableFromInline var current = 0

        @inlinable init(maximum: Int, useDeque: Bool, cancellation: GraphCancellation) {
            self.cancellation = cancellation
            precondition(maximum >= 0 && maximum < Int.max)
            self.maximum = maximum
            buckets = useDeque ? [] : Array(repeating: [], count: maximum + 1)
        }

        @inlinable mutating func insert(_ vertex: Vertex, at distance: Int) {
            if buckets.isEmpty {
                if distance == current { binary.prepend((vertex, distance)) } else { binary.append((vertex, distance)) }
            } else {
                buckets[distance % buckets.count].append(vertex)
                pending += 1
            }
        }

        @inlinable mutating func pop() -> (vertex: Vertex, distance: Int)? {
            if buckets.isEmpty {
                guard let entry = binary.popFirst() else { return nil }
                current = entry.1
                return entry
            }
            while pending > 0 {
                if let vertex = buckets[current % buckets.count].popLast() {
                    pending -= 1
                    return (vertex, current)
                }
                current += 1
            }
            return nil
        }

        @inlinable mutating func advance<G: IncidenceGraph, Map: MutablePropertyMap<Vertex, Int?>>(
            in graph: G,
            rows: SearchRows<G>? = nil,
            distances: inout Map,
            weight: (G.EdgeDescriptor) -> Int,
            observation: AlgorithmObservation<Dial<G>.Event>?,
            until maximumDistance: Int? = nil,
            expandingGoal: Bool = true,
            matching isGoal: (Vertex) -> Bool = { _ in true },
            tied: (Vertex, Vertex, G.EdgeDescriptor) -> Void = { _, _, _ in },
            predecessor: (Vertex, Vertex, G.EdgeDescriptor) -> Void
        ) -> (vertex: Vertex, distance: Int)? where G.VertexDescriptor == Vertex {
            while !cancellation.hasRunOut, let entry = next(in: distances) {
                guard !cancellation.hasRunOut else {
                    // A map read cancelled before settlement. The popped entry
                    // is no longer in the queue for finish to discard.
                    distances[entry.vertex] = nil
                    return nil
                }
                if let maximumDistance, entry.distance > maximumDistance { return nil }
                if !expandingGoal {
                    let matched = isGoal(entry.vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    if matched { return entry }
                }
                observation?.receive(.vertexExamined(entry.vertex))
                let limit = maximum
                let cancellation = self.cancellation
                func scan(_ edges: @autoclosure () -> some Sequence<G.EdgeDescriptor>) {
                    relax(
                        along: edges(),
                        in: graph,
                        distances: &distances,
                        cancellation: cancellation,
                        candidate: { edge, _ in
                            let cost = weight(edge)
                            precondition((0 ... limit).contains(cost))
                            return entry.distance + cost
                        },
                        improved: { edge, next, cost in
                            predecessor(entry.vertex, next, edge)
                            guard !cancellation.hasRunOut else { return }
                            observation?.receive(.edgeRelaxed(.init(edge: edge, newCost: cost)))
                        },
                        unchanged: { edge, next, equal in if equal { tied(entry.vertex, next, edge) } }
                    )
                }
                if let rows, SearchRows<G>.needsReplay {
                    scan(rows.edges(of: entry.vertex, in: graph, cancellation: cancellation))
                } else {
                    scan(graph.outgoingEdges(of: entry.vertex))
                }
                guard !cancellation.hasRunOut else { return nil }
                if expandingGoal && isGoal(entry.vertex) { return cancellation.hasRunOut ? nil : entry }
            }
            return nil
        }
    }
#endif
