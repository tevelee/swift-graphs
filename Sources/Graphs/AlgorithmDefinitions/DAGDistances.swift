#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension TopologicallyOrderedGraph where VertexDescriptor: Hashable {
        #if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
            /// The old spelling could silently choose Dijkstra when the caller expected a checked row.
            @inlinable
            @available(*, deprecated, message: "Use checkedShortestDistances for a complete row or pass .dijkstra(weight:) explicitly.")
            public func shortestDistances<W: NonnegativeWeight & AdditiveArithmetic & Comparable>(
                from source: VertexDescriptor,
                weight: CostDefinition<Self, W>
            ) -> [VertexDescriptor: W.Distance] {
                shortestDistances(from: source, using: .dijkstra(weight: weight))
            }
        #endif

        /// Counts paths from the source to every listed vertex using the supplied order.
        ///
        /// The empty path counts once at the source. Unreachable vertices get zero.
        /// Each parallel edge contributes separately. The number of paths can grow
        /// exponentially. Pass `as: UInt64.self` to choose another integer type.
        ///
        /// - Returns: The complete counts, or nil if the source is missing, any count
        ///   would overflow, or a cancellable view stopped.
        /// - Complexity: O(V + E) expected time and O(V) space.
        @inlinable
        public func pathCounts<Count: FixedWidthInteger>(
            from source: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> [VertexDescriptor: Count]? {
            let cancellation = GraphCancellation(Self.self)
            var foundSource = false
            var counts: [VertexDescriptor: Count] = [:]
            let complete = topologicalPass(
                in: &counts,
                label: { map, vertex -> Count? in
                    let isSource = vertex == source
                    guard !cancellation.hasRunOut else { return nil }
                    if isSource {
                        foundSource = true
                        map[vertex] = 1
                        return 1
                    }
                    // Every reached vertex already has its positive final count.
                    if let count = map[vertex] { return count }
                    guard !cancellation.hasRunOut else { return nil }
                    map[vertex] = 0
                    return nil
                },
                send: { map, count, _, next in
                    let (sum, overflow) = map[next, default: 0].addingReportingOverflow(count)
                    guard !overflow, !cancellation.hasRunOut else { return false }
                    map[next] = sum
                    return true
                }
            )
            return complete && foundSource ? counts : nil
        }

        /// Computes the minimum cost to each reachable vertex in topological order.
        ///
        /// Distances start at zero at the source. Weights can be negative. To supply a
        /// property map or observe examined edges, use `shortestDistances(from:storingIn:using:)`
        /// with `.dag(weight:)`.
        ///
        /// - Returns: A complete row omitting unreachable vertices. Returns nil for a
        ///   missing source, cancellation, an out-of-range final integer distance or
        ///   a nonfinite floating-point sum.
        /// - Complexity: O(V + E) expected time and O(V) space.
        @inlinable
        public func checkedShortestDistances<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [VertexDescriptor: Weight]? {
            var distances = SparsePropertyMap<VertexDescriptor, Weight>()
            let complete = shortestDistances(from: source, storingIn: &distances, using: .dag(weight: weight))
            return complete ? distances.values : nil
        }

        /// Computes the maximum cost to each reachable vertex in topological order.
        ///
        /// The source has distance zero. Negative weights are allowed, even when
        /// every path to a destination has negative cost.
        ///
        /// - Returns: A complete row omitting unreachable vertices. Returns nil for a
        ///   missing source, cancellation, an out-of-range final integer distance or
        ///   a nonfinite floating-point sum.
        /// - Complexity: O(V + E) expected time and O(V) space.
        @inlinable
        public func checkedLongestDistances<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> [VertexDescriptor: Weight]? {
            var distances = SparsePropertyMap<VertexDescriptor, Weight>()
            let strategy = DAGPaths<Self, Weight>(weight: weight)
            let complete = strategy.writeDistances(from: source, in: self, storingIn: &distances, observation: nil, preferring: { $0 > $1 })
            return complete ? distances.values : nil
        }
    }

    extension TopologicallyOrderedGraph where VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Keeps the vertices and edges on any longest path from source to destination.
        ///
        /// Ties, including tied parallel edges, remain available to subsequent queries.
        /// For example, count all critical paths with `pathCounts(from:)` on this view.
        /// The view preserves descriptors, payloads and the relative topological order.
        /// The view reuses outgoing rows when the graph can supply them only once.
        /// Keep the base graph and costs stable. Ties use exact comparison of the
        /// accumulated labels. Prefer integer units for exact critical-path analysis.
        ///
        /// - Returns: Nil for a missing endpoint, an unreachable destination, cancellation
        ///   or a nonfinite floating-point sum. Equal endpoints keep only that vertex.
        /// - Complexity: O(V + E) expected time and space, independent of the number of paths.
        @inlinable
        public func longestPathSubgraph<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> FilteredGraphView<Self>? {
            var strategy = DAGPaths<Self, Weight>(weight: weight)
            if SearchRows<Self>.needsReplay { strategy.rows = SearchRows([], preservingSelection: true) }
            let cancellation = GraphCancellation(Self.self)
            guard let row = strategy.criticalLabels(from: source, in: self),
                row[destination] != nil, !cancellation.hasRunOut
            else { return nil }
            var vertices: Set<VertexDescriptor> = [destination]
            var edges = Set<EdgeDescriptor>()
            var pending = [destination]
            var retained: [VertexDescriptor: [EdgeDescriptor]] = [:]
            while let vertex = pending.popLast() {
                guard !cancellation.hasRunOut else { return nil }
                // The completed pass drained every reachable row. Keep only the
                // rows on critical paths, in their original incidence order.
                if let rows = strategy.rows {
                    let prefix = rows.prefix(self, vertex)
                    guard !cancellation.hasRunOut else { return nil }
                    retained[vertex] = prefix.values
                }
                guard !cancellation.hasRunOut else { return nil }
                for (parent, edge) in row[vertex]?.predecessors ?? [] {
                    guard !cancellation.hasRunOut else { return nil }
                    edges.insert(edge)
                    guard !cancellation.hasRunOut else { return nil }
                    if vertices.insert(parent).inserted { pending.append(parent) }
                }
            }
            guard !cancellation.hasRunOut else { return nil }
            var result = FilteredGraphView(base: self, includeVertex: vertices.contains, includeEdge: edges.contains)
            if let rows = strategy.rows {
                let inputs = FilteredGraphView<Self>.Inputs()
                inputs.row = { (retained[$0] ?? []).lazy.map(unchangedIncidence) }
                if let listing = rows.listing {
                    var original: [EdgeDescriptor] = []
                    for vertex in cancellation.elements(self.vertices()) where vertices.contains(vertex) {
                        guard !cancellation.hasRunOut else { return nil }
                        original.append(contentsOf: cancellation.elements(listing(vertex)))
                    }
                    guard !cancellation.hasRunOut else { return nil }
                    inputs.edges = original
                }
                result.inputs = inputs
            }
            return result
        }
    }
#endif
