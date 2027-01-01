/// A strategy for finding the highest-cost path between two endpoints.
public protocol LongestPathAlgorithm<Graph>: AlgorithmObserving {
    /// The graph to search.
    associatedtype Graph: IncidenceGraph

    /// Returns nil when the strategy cannot establish a longest path.
    func longestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> GraphPath<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

extension IncidenceGraph {
    /// Finds a longest route between two vertices. The Connectivity trait provides
    /// `.dag(weight:)` for hashable vertices. It returns `nil` if a route between the endpoints can traverse a cycle.
    @inlinable
    public func longestPath(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some LongestPathAlgorithm<Self>
    ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
        algorithm.longestPath(from: source, to: destination, in: self, observation: nil)
    }
}

extension ObservedAlgorithm: LongestPathAlgorithm where Base: LongestPathAlgorithm {
    /// Forwards both observers to the selected strategy.
    @inlinable
    public func longestPath(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> GraphPath<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
        withObservation(observation) { base, combined in base.longestPath(from: source, to: destination, in: graph, observation: combined) }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where VertexDescriptor: Hashable {
        /// Finds the route of greatest total weight between two vertices.
        ///
        /// Weights can be negative. Only the vertices on a route matter, so a cycle elsewhere has no effect and a
        /// lazy graph needs no vertex list.
        ///
        /// - Parameters:
        ///   - source: The vertex to start from.
        ///   - destination: The vertex to reach.
        ///   - weight: The weight of each edge.
        /// - Returns: A longest path, or `nil` when the destination is unreachable, a route can go around a cycle or the total
        ///   does not fit the weight type.
        /// - Complexity: O(V + E) over the part of the graph reachable from the source.
        @inlinable
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            longestPath(from: source, to: destination, using: .dag(weight: weight))
        }
    }

    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds the path of greatest total weight anywhere in an acyclic graph.
        ///
        /// When edges carry the duration of a step, this is the critical path. Its length is the shortest time in which
        /// everything can finish, and delaying any step on it delays the whole plan.
        ///
        /// ```swift
        /// let critical = tasks.longestPath(weight: .value(\.days))
        /// ```
        ///
        /// The sort reads each outgoing row once. The path search reuses those edges and their destinations.
        ///
        /// - Parameter weight: The weight of each edge.
        /// - Returns: A longest path, or `nil` when the graph is empty, has a cycle or the total does not fit the weight type.
        ///   A path of one vertex means that no edge adds weight.
        /// - Complexity: O(V + E).
        @inlinable
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            // Finish the order before evaluating any weights. Even a disconnected cycle rules out a critical path.
            var schedule = Kahn<Self>.Generations(graph: self, observation: nil, retainingEdges: true)
            while schedule.advance() != nil {}
            guard !schedule.incomplete else { return nil }
            return criticalPath(in: schedule.order, weight: weight) { vertex, visit in
                guard let range = schedule.rows.ranges[vertex] else { return true }
                for index in range {
                    guard !schedule.cancellation.hasRunOut else { return false }
                    if let target = schedule.rows.targets[index] { visit(schedule.rows.edges[index], target) }
                }
                return true
            }
        }

        @inlinable
        func criticalPath<Weight: AdditiveArithmetic & Comparable>(
            in order: [VertexDescriptor],
            weight: CostDefinition<Self, Weight>,
            forEachSuccessor: (VertexDescriptor, (EdgeDescriptor, VertexDescriptor) -> Void) -> Bool
        ) -> GraphPath<VertexDescriptor, EdgeDescriptor>? {
            let cancellation = GraphCancellation(Self.self)
            guard var end = order.first else { return nil }
            var search = DAGPathLabels<VertexDescriptor, EdgeDescriptor, Weight>()
            for vertex in order {
                guard !cancellation.hasRunOut else { return nil }
                // A path can start anywhere, so never extend one that costs more than it has gained.
                search.restartIfNegative(at: vertex)
                if search.total(at: vertex) > search.total(at: end) { end = vertex }
                guard !cancellation.hasRunOut else { return nil }
                let valid = forEachSuccessor(vertex) { edge, next in
                    let cost = weight.costToExplore(edge, self)
                    guard !cancellation.hasRunOut else { return }
                    search.relax(edge, from: vertex, to: next, weight: cost, preferring: { $0 > $1 })
                }
                guard valid, !cancellation.hasRunOut else { return nil }
            }
            return search.path(to: end, cancellation: cancellation)
        }
    }

    extension TopologicalSortResult {
        /// Computes the critical path in the original, unchanged graph without sorting again.
        /// This reads the outgoing edges in the saved order. For single-pass rows, call
        /// `graph.longestPath(weight:)` directly so the sort and path search share the input.
        /// For an order you construct yourself, this also reads the vertex listing once and checks
        /// each edge as it goes. Weights can be evaluated before an invalid order is detected.
        /// Returns nil for an empty graph, an invalid order, exhausted rows from a previous sort,
        /// or a total that does not fit the weight type.
        @inlinable
        public func longestPath<G: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            in graph: G,
            weight: CostDefinition<G, Weight>
        ) -> GraphPath<Vertex, G.EdgeDescriptor>? where G.VertexDescriptor == Vertex {
            guard isValid, !sortedVertices.isEmpty, !graph.hasRunOut else { return nil }
            guard let expected = scannedIncidences else {
                guard var scan = TopologicalOrderScan<Vertex>(graph, count: sortedVertices.count) else { return nil }
                return graph.criticalPath(in: sortedVertices, weight: weight) { vertex, visit in
                    scan.scan(from: vertex, in: graph) { _, edge, next, _ in visit(edge, next) }
                }
            }

            // A built-in sort already checked the order. Reuse it without reopening
            // the listing, but do not mistake consumed rows for isolated vertices.
            var scanned = 0
            let path = graph.criticalPath(in: sortedVertices, weight: weight) { vertex, visit in
                for edge in graph.outgoingEdges(of: vertex) {
                    guard !graph.hasRunOut else { return false }
                    scanned += 1
                    let next = graph.destination(of: edge)
                    guard !graph.hasRunOut else { return false }
                    if let next { visit(edge, next) }
                }
                return true
            }
            return scanned == expected ? path : nil
        }
    }
#endif
