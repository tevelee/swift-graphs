#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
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
        mutating func next<Map: PropertyMap<Vertex, Distance?>>(in distances: Map) -> (vertex: Vertex, distance: Distance)? {
            while let entry = pop() {
                if distances[entry.vertex] == entry.distance { return entry }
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
            while let pending = next(in: distances) {
                distances[pending.vertex] = nil
                exhausted = false
            }
            return exhausted && !cancellation.hasRunOut
        }

        /// Enqueue strict improvements only. Equal predecessors can be recorded even after settlement.
        @inlinable
        mutating func relax<G: IncidenceGraph, Map: MutablePropertyMap<Vertex, Distance?>>(
            from vertex: Vertex,
            in graph: G,
            distances: inout Map,
            examining: (G.EdgeDescriptor) -> Void = { _ in },
            candidate: (G.EdgeDescriptor, Vertex) -> Distance?,
            improved: (G.EdgeDescriptor, Vertex, Distance) -> Void,
            unchanged: (G.EdgeDescriptor, Vertex, Bool) -> Void
        ) where G.VertexDescriptor == Vertex {
            for edge in graph.outgoingEdges(of: vertex) {
                examining(edge)
                guard let next = graph.destination(of: edge) else { continue }
                guard let offer = candidate(edge, next) else {
                    unchanged(edge, next, false)
                    continue
                }
                if let known = distances[next], known <= offer {
                    unchanged(edge, next, known == offer)
                    continue
                }
                distances[next] = offer
                insert(next, at: offer)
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
        @usableFromInline var queue = PriorityQueue<Entry>()
        @inlinable init() {}
        @inlinable mutating func insert(_ vertex: Vertex, at distance: Distance) { queue.enqueue(Entry(vertex, distance)) }
        @inlinable mutating func pop() -> (vertex: Vertex, distance: Distance)? {
            queue.dequeue().map { ($0.vertex, $0.distance) }
        }
    }
#endif
