#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Returns the minimum cost to each reachable vertex for integer edge weights in the given bound.
        @inlinable
        public func shortestDistances(
            from source: VertexDescriptor,
            maximumEdgeWeight: Int,
            weight: (EdgeDescriptor) -> Int
        ) -> [VertexDescriptor: Int] {
            shortestDistances(
                from: source,
                maximumEdgeWeight: maximumEdgeWeight,
                storingIn: SparseDistances<VertexDescriptor>(),
                weight: weight
            ).values
        }
    }

    extension IncidenceGraph {
        /// Minimum distances for edges with integer weights in `0...maximumEdgeWeight`.
        ///
        /// Dial's algorithm groups the frontier by distance in a circular array of buckets.
        /// Use a small upper bound and a map initially containing nil at every vertex.
        /// Distances must fit in an Int. Unreachable vertices keep their initial nil value.
        /// - Complexity: O(E + V × (W + 1)) time and O(E + V + W) space for maximum weight W.
        @inlinable
        public func shortestDistances<Map: MutablePropertyMap>(
            from source: VertexDescriptor,
            maximumEdgeWeight: Int,
            storingIn emptyMap: Map,
            weight: (EdgeDescriptor) -> Int
        ) -> Map where Map.Key == VertexDescriptor, Map.Value == Int? {
            precondition(maximumEdgeWeight >= 0 && maximumEdgeWeight < Int.max)
            let bucketCount = maximumEdgeWeight + 1
            var buckets = Array(repeating: [VertexDescriptor](), count: bucketCount)
            var distances = emptyMap
            distances[source] = 0
            buckets[0].append(source)
            var pending = 1
            var distance = 0

            while pending > 0 {
                guard let vertex = buckets[distance % bucketCount].popLast() else {
                    distance += 1
                    continue
                }
                pending -= 1
                guard distances[vertex] == distance else { continue }

                for edge in outgoingEdges(of: vertex) {
                    guard let next = destination(of: edge) else { continue }
                    let cost = weight(edge)
                    precondition((0 ... maximumEdgeWeight).contains(cost))
                    let candidate = distance + cost
                    if let known = distances[next], known <= candidate { continue }
                    distances[next] = candidate
                    buckets[candidate % bucketCount].append(next)
                    pending += 1
                }
            }
            return distances
        }
    }
#endif
