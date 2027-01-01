#if !GRAPHS_USES_TRAITS || GRAPHS_ROUTING
    /// Directed ALT (A*, landmarks and the triangle inequality). Keep the graph and
    /// edge costs stable. Use finite distances that preserve triangle inequalities
    /// under addition and subtraction. Prefer scaled integers when rounding could change route order.
    public struct LandmarkIndex<G: BidirectionalGraph, Distance: AdditiveArithmetic & Comparable> where G.VertexDescriptor: Hashable {
        @usableFromInline typealias Vertex = G.VertexDescriptor
        @usableFromInline
        struct Table {
            @usableFromInline let landmark: Vertex
            @usableFromInline let forward: [Vertex: Distance]
            @usableFromInline let backward: [Vertex: Distance]
            @usableFromInline let ceiling: Distance

            @inlinable
            init(landmark: Vertex, forward: [Vertex: Distance], backward: [Vertex: Distance], ceiling: Distance) {
                self.landmark = landmark
                self.forward = forward
                self.backward = backward
                self.ceiling = ceiling
            }

            @inlinable
            func nearestDistance(to vertex: Vertex, including current: Cost<Distance>, cancellation: GraphCancellation) -> Cost<Distance>? {
                guard let outward = cancellation.checkedRead(forward[vertex]),
                    let inward = cancellation.checkedRead(backward[vertex])
                else { return nil }
                let distance = min(outward.map(Cost.finite) ?? .infinite, inward.map(Cost.finite) ?? .infinite)
                return cancellation.checkedRead(min(current, distance))
            }
        }
        @usableFromInline let tables: [Table]

        @inlinable
        init(tables: [Table]) { self.tables = tables }

        /// The selected vertices in preprocessing order.
        public var landmarks: [G.VertexDescriptor] { tables.map(\.landmark) }

        /// Combines the forward and reverse triangle inequalities in O(number of landmarks).
        /// With no usable bounds this is the zero heuristic. Use with the same graph and costs.
        @inlinable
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

    extension LandmarkIndex.Table: Sendable where G.VertexDescriptor: Sendable, Distance: Sendable {}
    extension LandmarkIndex: Sendable where G.VertexDescriptor: Sendable, Distance: Sendable {}

    extension BidirectionalGraph where VertexDescriptor: Hashable {
        // A build owns one input shared by every landmark and both directions.
        // Keep only the distance tables once preprocessing finishes.
        @inlinable
        func landmarkReader<W: NonnegativeWeight>(
            weight: CostDefinition<Self, W>
        ) -> (VertexDescriptor) -> LandmarkIndex<Self, W.Distance>.Table? {
            func reader<Input: BidirectionalGraph>(
                _ graph: Input,
                weight: CostDefinition<Input, W>
            ) -> (VertexDescriptor) -> LandmarkIndex<Self, W.Distance>.Table? where Input.VertexDescriptor == VertexDescriptor {
                let cancellation = GraphCancellation(Input.self)
                let reverse = ReversedGraphView(base: graph)
                let reverseWeight: CostDefinition<ReversedGraphView<Input>, W> = weight.lifted(through: \.base)
                return { landmark in
                    guard !cancellation.hasRunOut else { return nil }
                    let forward = graph.shortestDistances(from: landmark, using: .dijkstra(weight: weight))
                    guard !cancellation.hasRunOut else { return nil }
                    let backward = reverse.shortestDistances(from: landmark, using: .dijkstra(weight: reverseWeight))
                    // The reverse search always includes the landmark at distance zero.
                    guard let ceiling = cancellation.extremum(in: backward.values, by: <) else { return nil }
                    return .init(landmark: landmark, forward: forward, backward: backward, ceiling: ceiling)
                }
            }

            if Self.self is any RepeatableIncidenceRows.Type { return reader(self, weight: weight) }
            return reader(memoized(), weight: weight.lifted(through: \.base))
        }

        /// Precomputes two Dijkstra distance maps per distinct landmark on a finite graph.
        /// The index uses O(landmarks × vertices) space. A build may temporarily retain
        /// O(V + E) input for single-pass rows. Cancellation discards partial bounds.
        @inlinable
        public func landmarks<W: NonnegativeWeight>(
            _ landmarks: some Sequence<VertexDescriptor>,
            weight: CostDefinition<Self, W>
        ) -> LandmarkIndex<Self, W.Distance> {
            let read = landmarkReader(weight: weight)
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []
            var seen = Set<VertexDescriptor>()
            GraphCancellation(Self.self).forEach(landmarks) { landmark in
                guard seen.insert(landmark).inserted, let table = read(landmark) else { return }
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
        /// Preprocessing may retain O(V + E) input to share single-pass rows across searches.
        @inlinable
        public func landmarks<W: NonnegativeWeight>(count: Int, weight: CostDefinition<Self, W>) -> LandmarkIndex<Self, W.Distance> {
            precondition(count >= 0)
            let cancellation = GraphCancellation(Self.self)
            guard count > 0, !cancellation.hasRunOut else { return LandmarkIndex(tables: []) }
            var input = cancellation.elements(vertices()).makeIterator()
            var seen = Set<VertexDescriptor>()
            var candidates: [(vertex: VertexDescriptor, nearest: Cost<W.Distance>)] = []
            let read = landmarkReader(weight: weight)
            var tables: [LandmarkIndex<Self, W.Distance>.Table] = []

            func nextLandmark() -> VertexDescriptor? {
                // All buffered vertices are covered. Only the newest table can improve their scores.
                var best = 0
                if let latest = tables.last {
                    for i in candidates.indices {
                        let candidate = candidates[i]
                        guard let nearest = latest.nearestDistance(to: candidate.vertex, including: candidate.nearest, cancellation: cancellation) else {
                            return nil
                        }
                        candidates[i].nearest = nearest
                        if nearest > candidates[best].nearest { best = i }
                    }
                }
                // The first uncovered vertex wins every tie. Leave the suffix for the next round.
                while let vertex = input.next() {
                    guard seen.insert(vertex).inserted else { continue }
                    var nearest = Cost<W.Distance>.infinite
                    for table in tables {
                        guard let updated = table.nearestDistance(to: vertex, including: nearest, cancellation: cancellation) else { return nil }
                        nearest = updated
                    }
                    if nearest == .infinite { return vertex }
                    if candidates.isEmpty || nearest > candidates[best].nearest { best = candidates.count }
                    candidates.append((vertex, nearest))
                }
                guard !candidates.isEmpty, !cancellation.hasRunOut else { return nil }
                return candidates.remove(at: best).vertex
            }

            while tables.count < count, !cancellation.hasRunOut, let next = nextLandmark(), let table = read(next) {
                tables.append(table)
            }
            return LandmarkIndex(tables: hasRunOut ? [] : tables)
        }
    }
#endif
