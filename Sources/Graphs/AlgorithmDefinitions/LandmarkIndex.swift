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

            func distance(to vertex: Vertex) -> Cost<Distance> {
                min(forward[vertex].map(Cost.finite) ?? .infinite, backward[vertex].map(Cost.finite) ?? .infinite)
            }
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
        private func landmarkTable<W: NonnegativeWeight>(
            at landmark: VertexDescriptor,
            weight: CostDefinition<Self, W>
        ) -> LandmarkIndex<Self, W.Distance>.Table? {
            guard !hasRunOut else { return nil }
            let forward = shortestDistances(from: landmark, using: .dijkstra(weight: weight))
            guard !hasRunOut else { return nil }
            let reverse = ReversedGraphView(base: self)
            let reverseWeight: CostDefinition<ReversedGraphView<Self>, W> = weight.lifted(through: \.base)
            let backward = reverse.shortestDistances(from: landmark, using: .dijkstra(weight: reverseWeight))
            guard !hasRunOut else { return nil }
            return .init(landmark: landmark, forward: forward, backward: backward, ceiling: backward.values.max() ?? .zero)
        }

        /// Precomputes two Dijkstra distance maps per distinct landmark on a finite graph.
        /// Space is O(landmarks × vertices). A cancelled build discards partial bounds.
        public func landmarks<W: NonnegativeWeight>(
            _ landmarks: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> LandmarkIndex<Self, W.Distance> {
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []
            var seen = Set<VertexDescriptor>()
            GraphCancellation(Self.self).forEach(landmarks) { landmark in
                guard seen.insert(landmark).inserted, let table = landmarkTable(at: landmark, weight: weight) else { return }
                tables.append(table)
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }

    extension BidirectionalGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Selects up to count landmarks, starting with the first listed vertex. Each
        /// subsequent vertex maximizes its nearest distance to a landmark in either
        /// direction. Uncovered vertices come first, ties follow vertex iteration order.
        /// Each selected landmark requires just one forward and one reverse search.
        /// Selection reads the vertex list once, stopping as soon as the choices are known.
        public func landmarks<W: NonnegativeWeight>(count: Int, weight: CostDefinition<Self, W>) -> LandmarkIndex<Self, W.Distance> {
            precondition(count >= 0)
            let cancellation = GraphCancellation(Self.self)
            guard count > 0, !cancellation.hasRunOut else { return LandmarkIndex(tables: []) }
            var input = cancellation.elements(vertices()).makeIterator()
            var seen = Set<VertexDescriptor>()
            var candidates: [(vertex: VertexDescriptor, nearest: Cost<W.Distance>)] = []
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []

            func nextLandmark() -> VertexDescriptor? {
                // All buffered vertices are covered. Only the newest table can improve their scores.
                var best = 0
                if let latest = tables.last {
                    for i in candidates.indices {
                        guard !cancellation.hasRunOut else { return nil }
                        candidates[i].nearest = min(candidates[i].nearest, latest.distance(to: candidates[i].vertex))
                        if candidates[i].nearest > candidates[best].nearest { best = i }
                    }
                }
                // The first uncovered vertex wins every tie. Leave the suffix for the next round.
                while let vertex = input.next() {
                    guard seen.insert(vertex).inserted else { continue }
                    var nearest = Cost<W.Distance>.infinite
                    for table in tables {
                        guard !cancellation.hasRunOut else { return nil }
                        nearest = min(nearest, table.distance(to: vertex))
                    }
                    if nearest == .infinite { return vertex }
                    if candidates.isEmpty || nearest > candidates[best].nearest { best = candidates.count }
                    candidates.append((vertex, nearest))
                }
                guard !candidates.isEmpty, !cancellation.hasRunOut else { return nil }
                return candidates.remove(at: best).vertex
            }

            while tables.count < count, !cancellation.hasRunOut, let next = nextLandmark(), let table = landmarkTable(at: next, weight: weight) {
                tables.append(table)
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }
#endif
