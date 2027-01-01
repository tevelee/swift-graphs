#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension GraphCancellation {
        // The last comparison can cancel even when every search finished.
        @inlinable
        func extremum<D>(in costs: some Sequence<D>, by precedes: (D, D) -> Bool) -> D? {
            guard enabled else { return costs.max(by: precedes) }
            let result = elements(costs).max(by: precedes)
            return hasRunOut ? nil : result
        }

        @inlinable
        func maximumDistance<Vertex, D: Comparable>(in row: [Vertex: D], vertexCount: Int) -> Cost<D>? {
            guard !hasRunOut else { return nil }
            guard row.count == vertexCount else { return .infinite }
            return extremum(in: row.values) { $0 < $1 }.map(Cost.finite)
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Returns the largest outgoing distance, infinite if a destination is missing.
        /// An incomplete search or invalid source returns nil.
        @inlinable
        public func eccentricity<D: Comparable>(of source: VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            let listed = vertexIndex().descriptors
            guard !hasRunOut, listed.contains(source), !hasRunOut else { return nil }
            let prepared = rowListingBinding(for: strategy, of: VertexDescriptor.self)?(listed.elements) ?? strategy
            var row = SparsePropertyMap<VertexDescriptor, D>()
            guard shortestDistances(from: source, storingIn: &row, using: prepared), !hasRunOut, row[source] != nil else { return nil }
            return GraphCancellation(Self.self).maximumDistance(in: row.values, vertexCount: listed.count)
        }

        /// Computes one row per distinct vertex, in first encounter order. Read both radius and diameter from this result to share the searches.
        /// Check `isComplete` to distinguish an empty graph from an incomplete search. Both have nil extrema.
        @inlinable
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<VertexDescriptor, A.Distance>
        where A.Graph == Self, A.Distance: Comparable {
            let listed = vertexIndex().descriptors.elements
            let cancellation = GraphCancellation(Self.self)
            var values: [VertexDescriptor: Cost<A.Distance>] = [:]
            let complete = strategy.forEachDistanceRow(from: listed, in: self, observation: nil) { source, row in
                guard let cost = cancellation.maximumDistance(in: row, vertexCount: listed.count) else { return }
                values[source] = cost
            }
            return .init(values: values, isComplete: complete)
        }

        /// Returns the minimum outgoing eccentricity.
        ///
        /// The radius is infinite if no vertex can reach every other vertex.
        /// An empty graph or incomplete search yields `nil`. For both radius
        /// and diameter, share one call to `eccentricities(using:)`.
        @inlinable
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            let costs = eccentricities(using: strategy).values.values
            return GraphCancellation(Self.self).extremum(in: costs) { $1 < $0 }
        }

        /// Returns the maximum outgoing eccentricity.
        ///
        /// The diameter is infinite if any ordered pair is unreachable.
        /// An empty graph or incomplete search yields `nil`. For both radius
        /// and diameter, share one call to `eccentricities(using:)`.
        @inlinable
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            let costs = eccentricities(using: strategy).values.values
            return GraphCancellation(Self.self).extremum(in: costs) { $0 < $1 }
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            /// Returns the largest outgoing cost using Dijkstra, infinite if a destination is missing.
            /// An incomplete search or invalid source returns nil.
            ///
            /// Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``. For negative weights, pass a strategy such as
            /// `.bellmanFord(weight:)` to `eccentricity(of:using:)`.
            @inlinable
            public func eccentricity<W: NonnegativeWeight>(of source: VertexDescriptor, weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                eccentricity(of: source, using: .dijkstra(weight: weight))
            }

            /// Computes one row at a time using Dijkstra. Read both radius and diameter from this result to share the searches.
            /// Check `isComplete` to distinguish an empty graph from an incomplete search. Both have nil extrema.
            @inlinable
            public func eccentricities<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Eccentricities<VertexDescriptor, W.Distance> {
                eccentricities(using: .dijkstra(weight: weight))
            }

            /// Returns the minimum outgoing eccentricity using Dijkstra.
            ///
            /// The radius is infinite if no vertex can reach every other vertex.
            /// An empty graph or incomplete search yields `nil`. For both radius
            /// and diameter, share one call to `eccentricities(weight:)`.
            @inlinable
            public func radius<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                radius(using: .dijkstra(weight: weight))
            }

            /// Returns the maximum outgoing eccentricity using Dijkstra.
            ///
            /// The diameter is infinite if any ordered pair is unreachable.
            /// An empty graph or incomplete search yields `nil`. For both radius
            /// and diameter, share one call to `eccentricities(weight:)`.
            @inlinable
            public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                diameter(using: .dijkstra(weight: weight))
            }
        #endif
    }
#endif
