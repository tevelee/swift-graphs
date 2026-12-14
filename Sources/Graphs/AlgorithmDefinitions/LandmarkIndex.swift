#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// Directed ALT (A*, landmarks and the triangle inequality). Keep the graph and
    /// edge costs stable. Integer distances keep subtraction exact.
    public struct LandmarkIndex<G: BidirectionalGraph, Distance: FixedWidthInteger> where G.VertexDescriptor: Hashable {
        typealias Vertex = G.VertexDescriptor
        struct Table {
            let forward: [Vertex: Distance]
            let backward: [Vertex: Distance]
            let ceiling: Distance
        }
        let tables: [Table]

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
        ) -> LandmarkIndex<Self, W.Distance> where W.Distance: FixedWidthInteger {
            let reverse = ReversedGraphView(base: self)
            let reverseWeight: CostDefinition<ReversedGraphView<Self>, W> = weight.lifted(through: \.base)
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []
            var seen = Set<VertexDescriptor>()
            for landmark in landmarks {
                if hasRunOut { break }
                guard seen.insert(landmark).inserted else { continue }
                let forward = shortestDistances(from: landmark, using: .dijkstra(weight: weight))
                let backward = reverse.shortestDistances(from: landmark, using: .dijkstra(weight: reverseWeight))
                tables.append(.init(forward: forward, backward: backward, ceiling: backward.values.max() ?? .zero))
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }
#endif
