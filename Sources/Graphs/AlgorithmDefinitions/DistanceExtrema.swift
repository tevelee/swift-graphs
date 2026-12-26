#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Returns the largest outgoing distance, infinite if a destination is missing.
        /// An incomplete search or invalid source returns nil.
        @inlinable
        public func eccentricity<D: Comparable>(of source: VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            let listed = vertexIndex().descriptors
            guard !hasRunOut, listed.contains(source) else { return nil }
            let prepared = rowListingBinding(for: strategy, of: VertexDescriptor.self)?(listed.elements) ?? strategy
            var row = SparsePropertyMap<VertexDescriptor, D>()
            guard shortestDistances(from: source, storingIn: &row, using: prepared), !hasRunOut, row[source] != nil else { return nil }
            return maximumDistance(in: row.values, vertexCount: listed.count)
        }

        /// Computes one row per distinct vertex, in first encounter order. Read both radius and diameter from this result to share the searches.
        /// Check `isComplete` to distinguish an empty graph from an incomplete search. Both have nil extrema.
        @inlinable
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<VertexDescriptor, A.Distance>
        where A.Graph == Self, A.Distance: Comparable {
            let listed = vertexIndex().descriptors.elements
            var values: [VertexDescriptor: Cost<A.Distance>] = [:]
            let complete = strategy.forEachDistanceRow(from: listed, in: self, observation: nil) { source, row in
                values[source] = maximumDistance(in: row, vertexCount: listed.count)
            }
            return .init(values: values, isComplete: complete)
        }

        @inlinable
        func maximumDistance<D: Comparable>(in row: [VertexDescriptor: D], vertexCount: Int) -> Cost<D> {
            guard row.count == vertexCount, let maximum = row.values.max() else { return .infinite }
            return .finite(maximum)
        }

        /// The minimum outgoing eccentricity of the graph.
        @inlinable
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            eccentricities(using: strategy).radius
        }

        /// The maximum outgoing eccentricity of the graph.
        @inlinable
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            eccentricities(using: strategy).diameter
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

            /// The minimum outgoing eccentricity of the graph using Dijkstra.
            @inlinable
            public func radius<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                eccentricities(weight: weight).radius
            }

            /// The maximum outgoing eccentricity of the graph using Dijkstra.
            @inlinable
            public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Self, W>) -> Cost<W.Distance>? {
                eccentricities(weight: weight).diameter
            }
        #endif
    }
#endif
