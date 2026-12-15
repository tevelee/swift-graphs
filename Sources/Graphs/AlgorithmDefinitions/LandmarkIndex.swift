#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    /// Directed ALT (A*, landmarks and the triangle inequality). Keep the graph and
    /// edge costs stable. Use finite distances that preserve triangle inequalities
    /// under addition and subtraction. Prefer scaled integers when rounding could change route order.
    public struct LandmarkIndex<G: BidirectionalGraph, Distance: AdditiveArithmetic & Comparable> where G.VertexDescriptor: Hashable {
        typealias Vertex = G.VertexDescriptor
        struct Table {
            let landmark: Vertex
            let forward: [Vertex: Distance]
            let backward: [Vertex: Distance]
            let ceiling: Distance
        }
        let tables: [Table]
        /// The selected vertices in preprocessing order.
        public var landmarks: [G.VertexDescriptor] { tables.map(\.landmark) }

        /// Combines the forward and reverse triangle inequalities in O(number of landmarks).
        /// With no usable bounds this is the zero heuristic. Use with the same graph and costs.
        public func heuristic(to goal: G.VertexDescriptor) -> Heuristic<G, Distance> {
            Heuristic { vertex, _ in
                var estimate = Distance.zero
                for table in tables {
                    if let target = table.forward[goal], let here = table.forward[vertex], target > here {
                        estimate = max(estimate, target - here)
                    }
                    // A missing reverse distance represents infinity. Dropping this term
                    // only at dead ends would violate consistency on edges into them.
                    if let target = table.backward[goal] {
                        let here = table.backward[vertex] ?? table.ceiling
                        if here > target { estimate = max(estimate, here - target) }
                    }
                }
                return estimate
            }
        }
    }

    extension BidirectionalGraph where VertexDescriptor: Hashable {
        /// Precomputes two Dijkstra distance maps per distinct landmark on a finite graph.
        /// Space is O(landmarks × vertices). A cancelled build discards partial bounds.
        public func landmarks<W: NonnegativeWeight>(
            _ landmarks: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> LandmarkIndex<Self, W.Distance> {
            let reverse = ReversedGraphView(base: self)
            let reverseWeight: CostDefinition<ReversedGraphView<Self>, W> = weight.lifted(through: \.base)
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []
            var seen = Set<VertexDescriptor>()
            for landmark in landmarks {
                if hasRunOut { break }
                guard seen.insert(landmark).inserted else { continue }
                let forward = shortestDistances(from: landmark, using: .dijkstra(weight: weight))
                let backward = reverse.shortestDistances(from: landmark, using: .dijkstra(weight: reverseWeight))
                tables.append(.init(landmark: landmark, forward: forward, backward: backward, ceiling: backward.values.max() ?? .zero))
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }
    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Selects up to count landmarks, starting with the first listed vertex. Each
        /// subsequent vertex maximizes its nearest distance to a landmark in either
        /// direction. Uncovered vertices come first, ties follow vertex iteration order.
        /// Each selected landmark requires just one forward and one reverse search.
        public func landmarks<W: NonnegativeWeight>(count: Int, weight: CostDefinition<Self, W>) -> LandmarkIndex<Self, W.Distance> {
            precondition(count >= 0)
            guard count > 0 else { return LandmarkIndex(tables: []) }
            var candidates = Array(vertices())
            var nearest: [VertexDescriptor: Cost<W.Distance>] = [:]
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []
            while tables.count < count, !hasRunOut, let next = candidates.max(by: { nearest[$0, default: .infinite] < nearest[$1, default: .infinite] }) {
                guard let table = landmarks([next], weight: weight).tables.first else { break }
                tables.append(table)
                candidates.removeAll { $0 == next }
                for v in candidates {
                    for distance in [table.forward[v], table.backward[v]] {
                        if let distance { nearest[v] = min(nearest[v, default: .infinite], .finite(distance)) }
                    }
                }
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }
#endif
