#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Returns the largest outgoing distance, infinite if a destination is missing.
        /// Use a complete distance strategy. Cancellation or an invalid source returns nil.
        public func eccentricity<D: Comparable>(of source: VertexDescriptor, using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            let listed = Array(vertices())
            guard !hasRunOut, listed.contains(source) else { return nil }
            let row = shortestDistances(from: source, using: strategy)
            guard !hasRunOut, row[source] != nil else { return nil }
            return maximumDistance(in: row, vertexCount: listed.count)
        }

        /// Computes one row at a time. Read both radius and diameter from this result to share the searches.
        public func eccentricities<A: ShortestDistancesAlgorithm>(using strategy: A) -> Eccentricities<VertexDescriptor, A.Distance>
        where A.Graph == Self, A.Distance: Comparable {
            let listed = Array(vertices())
            var values: [VertexDescriptor: Cost<A.Distance>] = [:]
            strategy.forEachDistanceRow(from: listed, in: self, observation: nil) { source, row in
                if row[source] != nil { values[source] = maximumDistance(in: row, vertexCount: listed.count) }
            }
            return .init(values: !hasRunOut && values.count == listed.count ? values : [:])
        }

        private func maximumDistance<D: Comparable>(in row: [VertexDescriptor: D], vertexCount: Int) -> Cost<D> {
            guard row.count == vertexCount, let maximum = row.values.max() else { return .infinite }
            return .finite(maximum)
        }

        /// The minimum outgoing eccentricity of the graph.
        public func radius<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            eccentricities(using: strategy).radius
        }

        /// The maximum outgoing eccentricity of the graph.
        public func diameter<D: Comparable>(using strategy: some ShortestDistancesAlgorithm<Self, D>) -> Cost<D>? {
            eccentricities(using: strategy).diameter
        }
    }
#endif
