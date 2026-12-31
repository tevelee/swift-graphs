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
        /// Measures outgoing distances, including the radius and diameter.
        /// Accessing this property reads no vertices or edges.
        @inlinable
        public var distanceMetrics: DistanceMetricQueries<Self> { .init(self) }
    }

    /// Queries about the greatest distance from each vertex to any destination.
    ///
    /// Each operation runs its own searches. To share work, call
    /// `graph.distanceMetrics.eccentricities(using: .bfs())` once and read
    /// the radius, diameter, center and periphery from the result.
    public struct DistanceMetricQueries<Base: IncidenceGraph & VertexListGraph> where Base.VertexDescriptor: Hashable {
        @usableFromInline let graph: Base

        @inlinable
        init(_ graph: Base) { self.graph = graph }

        /// Returns the largest outgoing distance, infinite if a destination is missing.
        /// An incomplete search or invalid source returns nil.
        @inlinable
        public func eccentricity<D: Comparable>(of source: Base.VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? {
            let listed = graph.vertexIndex().descriptors
            guard !graph.hasRunOut, listed.contains(source), !graph.hasRunOut else { return nil }
            let prepared = rowListingBinding(for: strategy, of: Base.VertexDescriptor.self)?(listed.elements) ?? strategy
            var row = SparsePropertyMap<Base.VertexDescriptor, D>()
            guard graph.shortestDistances(from: source, storingIn: &row, using: prepared), !graph.hasRunOut, row[source] != nil else { return nil }
            return GraphCancellation(Base.self).maximumDistance(in: row.values, vertexCount: listed.count)
        }

        /// Computes one row per distinct vertex, in first encounter order. Read both radius and diameter from this result to share the searches.
        /// Check `isComplete` to distinguish an empty graph from an incomplete search. Both have nil extrema.
        @inlinable
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<Base.VertexDescriptor, A.Distance>
        where A.Graph == Base, A.Distance: Comparable {
            let listed = graph.vertexIndex().descriptors.elements
            let cancellation = GraphCancellation(Base.self)
            var values: [Base.VertexDescriptor: Cost<A.Distance>] = [:]
            let complete = strategy.forEachDistanceRow(from: listed, in: graph, observation: nil) { source, row in
                guard let cost = cancellation.maximumDistance(in: row, vertexCount: listed.count) else { return }
                values[source] = cost
            }
            return .init(values: values, isComplete: complete)
        }

        /// The minimum outgoing eccentricity of the graph.
        @inlinable
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? {
            let costs = eccentricities(using: strategy).values.values
            return GraphCancellation(Base.self).extremum(in: costs) { $1 < $0 }
        }

        /// The maximum outgoing eccentricity of the graph.
        @inlinable
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Base, D>) -> Cost<D>? {
            let costs = eccentricities(using: strategy).values.values
            return GraphCancellation(Base.self).extremum(in: costs) { $0 < $1 }
        }

        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            /// Returns the largest outgoing cost using Dijkstra, infinite if a destination is missing.
            /// An incomplete search or invalid source returns nil.
            ///
            /// Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``. For negative weights, pass a strategy such as
            /// `.bellmanFord(weight:)` to `eccentricity(of:using:)`.
            @inlinable
            public func eccentricity<W: NonnegativeWeight>(of source: Base.VertexDescriptor, weight: CostDefinition<Base, W>) -> Cost<W.Distance>? {
                eccentricity(of: source, using: .dijkstra(weight: weight))
            }

            /// Computes one row at a time using Dijkstra. Read both radius and diameter from this result to share the searches.
            /// Check `isComplete` to distinguish an empty graph from an incomplete search. Both have nil extrema.
            @inlinable
            public func eccentricities<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Eccentricities<Base.VertexDescriptor, W.Distance> {
                eccentricities(using: .dijkstra(weight: weight))
            }

            /// The minimum outgoing eccentricity of the graph using Dijkstra.
            @inlinable
            public func radius<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Cost<W.Distance>? {
                radius(using: .dijkstra(weight: weight))
            }

            /// The maximum outgoing eccentricity of the graph using Dijkstra.
            @inlinable
            public func diameter<W: NonnegativeWeight>(weight: CostDefinition<Base, W>) -> Cost<W.Distance>? {
                diameter(using: .dijkstra(weight: weight))
            }
        #endif
    }

    extension DistanceMetricQueries: Sendable where Base: Sendable {}
#endif
