#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    import HeapModule

    /// Entries are extracted in nondecreasing distance order. A cheaper offer leaves a stale entry.
    @usableFromInline
    protocol DistanceFrontier {
        associatedtype Vertex
        associatedtype Distance: Comparable
        mutating func insert(_ vertex: Vertex, at distance: Distance)
        mutating func pop() -> (vertex: Vertex, distance: Distance)?
    }

    extension DistanceFrontier {
        @inlinable
        mutating func next<Map: PropertyMap<Vertex, Distance?>>(
            in distances: Map,
            cancellation: GraphCancellation = .init(enabled: false)
        ) -> (vertex: Vertex, distance: Distance)? {
            while !cancellation.hasRunOut, let entry = pop() {
                guard !cancellation.hasRunOut else { return nil }
                let known = distances[entry.vertex]
                guard !cancellation.hasRunOut else { return nil }
                if known == entry.distance { return cancellation.hasRunOut ? nil : entry }
            }
            return nil
        }

        /// A stopped search publishes settled distances only. Skip superseded
        /// offers so a stale entry cannot erase a vertex's final distance.
        @inlinable
        mutating func finish<Map: MutablePropertyMap<Vertex, Distance?>>(
            in distances: inout Map,
            cancellation: GraphCancellation
        ) -> Bool {
            var exhausted = true
            // Cleanup must drain the queue even when the search was cancelled.
            while let pending = next(in: distances) {
                distances[pending.vertex] = nil
                exhausted = false
            }
            return exhausted && !cancellation.hasRunOut
        }

        /// Enqueue strict improvements only. Equal predecessors can be recorded even after settlement.
        @inlinable
        mutating func relax<G: IncidenceGraph, Map: MutablePropertyMap<Vertex, Distance?>>(
            along edges: @autoclosure () -> some Sequence<G.EdgeDescriptor>,
            in graph: G,
            distances: inout Map,
            cancellation: GraphCancellation,
            examining: (G.EdgeDescriptor) -> Void = { _ in },
            candidate: (G.EdgeDescriptor, Vertex) -> Distance?,
            replacing: () -> Void = {},
            improved: (G.EdgeDescriptor, Vertex, Distance) -> Void,
            unchanged: (G.EdgeDescriptor, Vertex, Bool) -> Void
        ) where G.VertexDescriptor == Vertex {
            guard !cancellation.hasRunOut else { return }
            for edge in edges() {
                guard !cancellation.hasRunOut else { return }
                examining(edge)
                guard !cancellation.hasRunOut else { return }
                guard let next = graph.destination(of: edge) else { continue }
                guard !cancellation.hasRunOut else { return }
                let proposed = candidate(edge, next)
                guard !cancellation.hasRunOut else { return }
                guard let offer = proposed else {
                    unchanged(edge, next, false)
                    continue
                }
                let known = distances[next]
                guard !cancellation.hasRunOut else { return }
                if let known {
                    // Both comparisons can run client code. Finish them before
                    // recording a tie, reporting a rejection or replacing a label.
                    let keep = known <= offer
                    guard !cancellation.hasRunOut else { return }
                    if keep {
                        let tied = known == offer
                        guard !cancellation.hasRunOut else { return }
                        unchanged(edge, next, tied)
                        continue
                    }
                    replacing()
                }
                distances[next] = offer
                // Even if the map setter cancels, finish must clear this tentative distance.
                insert(next, at: offer)
                guard !cancellation.hasRunOut else { return }
                improved(edge, next, offer)
            }
        }
    }

    @usableFromInline
    struct HeapFrontier<Vertex, Distance: Comparable>: DistanceFrontier {
        @usableFromInline struct Entry: Comparable {
            @usableFromInline let vertex: Vertex
            @usableFromInline let distance: Distance
            @inlinable init(_ vertex: Vertex, _ distance: Distance) {
                self.vertex = vertex
                self.distance = distance
            }
            @inlinable static func < (lhs: Self, rhs: Self) -> Bool { lhs.distance < rhs.distance }
            @inlinable static func == (lhs: Self, rhs: Self) -> Bool { lhs.distance == rhs.distance }
        }
        @usableFromInline var queue = Heap<Entry>()
        @inlinable var count: Int { queue.count }

        /// A stopped search needs to discard current offers only. Scanning the
        /// heap in storage order avoids sorting labels that will never settle.
        @inlinable
        func discardPending<Map: MutablePropertyMap<Vertex, Distance?>>(
            in distances: inout Map,
            staleEntries: Int,
            onDiscard: (Vertex) -> Void
        ) {
            var pending = count - staleEntries
            for entry in queue.unordered {
                if staleEntries > 0, distances[entry.vertex] != entry.distance { continue }
                distances[entry.vertex] = nil
                onDiscard(entry.vertex)
                pending -= 1
                if pending == 0 { break }
            }
        }

        @inlinable init() {}
        @inlinable mutating func insert(_ vertex: Vertex, at distance: Distance) { queue.insert(Entry(vertex, distance)) }
        @inlinable mutating func pop() -> (vertex: Vertex, distance: Distance)? {
            queue.popMin().map { ($0.vertex, $0.distance) }
        }
    }
#endif
