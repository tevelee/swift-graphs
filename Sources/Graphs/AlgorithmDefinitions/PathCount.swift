#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Counts the routes between two vertices without listing them.
        ///
        /// Parallel edges give separate routes, and the route from a vertex to itself counts as one. The number
        /// grows exponentially with the size of the graph, so ask for a wider type when it can exceed `Int`.
        ///
        /// ```swift
        /// let routes = wiring.pathCount(from: "in", to: "out")
        /// let many = wiring.pathCount(from: "in", to: "out", as: Double.self)
        /// ```
        ///
        /// Only the vertices on a route matter. A cycle elsewhere has no effect, and a lazy graph needs no vertex list.
        ///
        /// - Returns: The number of routes, zero when the destination is unreachable, or `nil` when a route can
        ///   go around a cycle and there is no finite number.
        /// - Complexity: O(V + E) over the part of the graph reachable from the source.
        @inlinable
        public func pathCount<Count: Numeric>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            as type: Count.Type = Int.self
        ) -> Count? {
            guard let region = RouteRegion(in: self, from: source, to: destination) else { return nil }
            // Work backward so each vertex reads the completed counts of its successors.
            let counts = DictionaryPropertyMap<VertexDescriptor, Count>(defaultValue: 0)
            let routes = try? counts.tabulating(region.order.reversed()) { vertex, count in
                guard !hasRunOut else { throw CancellationError() }
                if vertex == destination { return 1 }
                var total: Count = 0
                for route in region.outgoing[vertex, default: []] {
                    guard !hasRunOut else { throw CancellationError() }
                    total += count(route.destination)
                }
                return total
            }
            return routes?[source]
        }
    }
#endif
