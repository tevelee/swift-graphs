#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable, EdgeDescriptor: Hashable {
        /// Hides every edge that is implied by a longer route between the same vertices.
        ///
        /// The view has the fewest edges that keep every vertex reachable from the same vertices as before. Use it to
        /// simplify a drawing, or to find dependencies that are declared although another one already brings them in.
        ///
        /// ```swift
        /// if let essential = modules.transitiveReduction() {
        ///     let redundant = modules.edges().filter { essential.destination(of: $0) == nil }
        /// }
        /// ```
        ///
        /// Of several parallel edges, the first in outgoing order stays. Parallel edges with equal descriptors, as in an
        /// ``InlineGraph`` with repeated edges, cannot be told apart and stay together.
        ///
        /// The view keeps single-pass vertex listings and outgoing rows available.
        /// Recreate the view after changing shared topology.
        ///
        /// - Returns: A filtered view, or `nil` for a cycle or interruption. For a graph with cycles,
        ///   reduce its ``condensation()`` instead.
        /// - Complexity: O(V × (V + E)) time in the worst case and O(V + E) auxiliary space.
        @inlinable
        public func transitiveReduction() -> FilteredGraphView<Self>? {
            transitiveReduction(using: .kahn())
        }

        /// Reduces a directed acyclic graph using the chosen topological sort.
        /// DFS and Kahn keep single-pass vertex listings and outgoing rows available
        /// to the view. Custom strategies that read the graph need repeatable inputs.
        @inlinable
        public func transitiveReduction(using algorithm: some TopologicalSortAlgorithm<Self>) -> FilteredGraphView<Self>? {
            guard !hasRunOut else { return nil }
            if Self.self is any StoredGraphInput.Type, algorithm is any ScansTopologicalInput {
                let order = topologicalSort(using: algorithm)
                guard let implied = impliedEdges(using: order) else { return nil }
                return filterEdges { !implied.contains($0) }
            }
            return reductionWithRetainedInput(using: algorithm)
        }

        @usableFromInline
        func reductionWithRetainedInput(using algorithm: some TopologicalSortAlgorithm<Self>) -> FilteredGraphView<Self>? {
            typealias Order = TopologicalSortResult<VertexDescriptor>
            typealias Rows = [VertexDescriptor: [EdgeDescriptor]]
            typealias Scan = (Order, Rows?, MemoizedGraph<Self>?)
            func scan<Sort: ScansTopologicalInput>(_ sort: Sort) -> Scan? {
                guard let graph = self as? Sort.Graph else { return nil }
                return sort.reductionInput(in: graph) as? Scan
            }
            if !(Self.self is any RepeatableIncidenceRows.Type),
                let sort = algorithm as? any ScansTopologicalInput, let (order, rows, cached) = scan(sort)
            {
                return reduced(using: order, listing: order.originalListing, rows: rows, cached: cached)
            }
            let order = topologicalSort(using: algorithm)
            let listing = algorithm is any ScansTopologicalInput ? order.originalListing : nil
            return reduced(using: order, listing: listing)
        }

        @usableFromInline
        func reduced(
            using order: TopologicalSortResult<VertexDescriptor>,
            listing: [VertexDescriptor]? = nil,
            rows: [VertexDescriptor: [EdgeDescriptor]]? = nil,
            cached: MemoizedGraph<Self>? = nil
        ) -> FilteredGraphView<Self>? {
            let cancellation = GraphCancellation(Self.self)
            guard order.isValid, !cancellation.hasRunOut else { return nil }

            // Validate and reduce the very same rows that the result will expose.
            // A standalone order has no edge storage, so retain the first read here.
            var input = filterEdges { _ in true }
            let inputs = FilteredGraphView<Self>.Inputs()
            inputs.vertices = listing ?? cancellation.collected(vertices())
            var selection: MemoizedGraph<Self>?
            if let rows {
                inputs.row = { (rows[$0] ?? []).lazy.map(unchangedIncidence) }
            } else if !(Self.self is any RepeatableIncidenceRows.Type) {
                let cached = cached ?? memoized()
                if cached.cache.keepsListing { selection = cached }
                inputs.row = { cached.outgoingEdges(of: $0).lazy.map(unchangedIncidence) }
            }
            input.inputs = inputs
            input.rowValidatesEndpoints = true
            guard input.respectsTopologicalOrder(order.sortedVertices, expectedIncidences: order.scannedIncidences),
                let implied = input.impliedEdges(using: order)
            else { return nil }
            if let selection {
                var original: [EdgeDescriptor] = []
                for vertex in cancellation.elements(inputs.vertices ?? []) {
                    guard let listing = selection.cache.pending[vertex]?.listing else { return nil }
                    original.append(contentsOf: cancellation.elements(listing(cancellation)))
                }
                guard !cancellation.hasRunOut else { return nil }
                inputs.edges = original
            }
            var result = filterEdges { !implied.contains($0) }
            result.inputs = inputs
            return result
        }

        @inlinable
        func impliedEdges(using order: TopologicalSortResult<VertexDescriptor>) -> Set<EdgeDescriptor>? {
            let cancellation = GraphCancellation(Self.self)
            guard order.isValid, !cancellation.hasRunOut else { return nil }
            let ordering = VertexOrdering(orderedVertices: order.sortedVertices)

            var implied: Set<EdgeDescriptor> = []
            for vertex in order.sortedVertices {
                guard !cancellation.hasRunOut else { return nil }
                // Nearer successors first, so a route to a successor is known before its direct edge is considered.
                let candidates = outgoingEdges(of: vertex).enumerated().compactMap { offset, edge in
                    destination(of: edge).map { (edge: edge, destination: $0, rank: (ordering.position(of: $0) ?? 0, offset)) }
                }
                let edges = cancellation.sorted(candidates) { $0.rank < $1.rank }
                guard edges.count > 1, let furthest = edges.last?.rank.0 else { continue }

                var reached: Set<VertexDescriptor> = []
                var kept = SparsePropertyMap<VertexDescriptor, EdgeDescriptor>()
                for (edge, destination, rank) in edges {
                    guard !cancellation.hasRunOut else { return nil }
                    guard reached.insert(destination).inserted else {
                        if kept[destination] != edge { implied.insert(edge) }
                        continue
                    }
                    kept[destination] = edge
                    guard rank.0 < furthest else { continue }
                    expandReachability(from: [destination], into: &reached) { (ordering.position(of: $0) ?? 0) <= furthest }
                }
            }
            return cancellation.hasRunOut ? nil : implied
        }
    }

    extension ScansTopologicalInput {
        fileprivate func reductionInput(
            in graph: Graph
        ) -> (
            TopologicalSortResult<Graph.VertexDescriptor>, [Graph.VertexDescriptor: [Graph.EdgeDescriptor]]?, MemoizedGraph<Graph>?
        ) {
            // The sort sees traversal order. The same reader can also supply
            // the unsorted edge listing without reopening the selection.
            if selectionReader(for: Graph.self) != nil {
                let cached = graph.memoized()
                let order = topologicalSort(in: cached, observation: nil, retaining: { _, _ in })
                return (order, nil, cached)
            }
            var rows: [Graph.VertexDescriptor: [Graph.EdgeDescriptor]] = [:]
            let order = topologicalSort(in: graph, observation: nil) { vertex, edge in
                rows[vertex, default: []].append(edge)
            }
            return (order, rows, nil)
        }
    }

    extension TopologicalSortResult {
        fileprivate var originalListing: [Vertex]? {
            switch generationPlan {
                case .fifo(let vertices, _), .levels(let vertices, _): return vertices
                case nil: return nil
            }
        }

        /// Uses this order to remove implied edges from its original, unchanged graph.
        /// The vertex listing and outgoing rows must still be readable. An
        /// incomplete or invalid order, cycle or interruption returns nil.
        @inlinable
        public func transitiveReduction<G: IncidenceGraph & VertexListGraph>(in graph: G) -> FilteredGraphView<G>?
        where G.VertexDescriptor == Vertex, G.EdgeDescriptor: Hashable {
            if G.self is any StoredGraphInput.Type {
                guard isValid, graph.respectsTopologicalOrder(sortedVertices, expectedIncidences: scannedIncidences),
                    let implied = graph.impliedEdges(using: self)
                else { return nil }
                return graph.filterEdges { !implied.contains($0) }
            }
            return graph.reduced(using: self)
        }
    }
#endif
