/// A strategy for finding the highest-cost path between two endpoints.
public protocol LongestPathAlgorithm<Graph>: AlgorithmObserving, AcyclicPathFactories {
    associatedtype Graph: IncidenceGraph

    /// Returns nil when the strategy cannot establish a longest path.
    func longestPath(
        from source: Graph.VertexDescriptor,
        to destination: Graph.VertexDescriptor,
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Path<Graph.VertexDescriptor, Graph.EdgeDescriptor>?
}

extension IncidenceGraph {
    /// Finds a longest route with the selected strategy.
    @inlinable
    public func longestPath(
        from source: VertexDescriptor,
        to destination: VertexDescriptor,
        using algorithm: some LongestPathAlgorithm<Self>
    ) -> Path<VertexDescriptor, EdgeDescriptor>? {
        algorithm.longestPath(from: source, to: destination, in: self, observation: nil)
    }
}

extension ObservedAlgorithm: LongestPathAlgorithm where Base: LongestPathAlgorithm {
    /// Forwards both observers to the selected strategy.
    public func longestPath(
        from source: Base.Graph.VertexDescriptor,
        to destination: Base.Graph.VertexDescriptor,
        in graph: Base.Graph,
        observation: AlgorithmObservation<Base.Event>?
    ) -> Path<Base.Graph.VertexDescriptor, Base.Graph.EdgeDescriptor>? {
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
        /// - Returns: A longest path, or `nil` when the destination is unreachable or a route can go around a cycle.
        /// - Complexity: O(V + E) over the part of the graph reachable from the source.
        @inlinable
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            from source: VertexDescriptor,
            to destination: VertexDescriptor,
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? {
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
        /// - Parameter weight: The weight of each edge.
        /// - Returns: A longest path, or `nil` when the graph is empty or has a cycle. A path of one vertex means that no edge adds weight.
        /// - Complexity: O(V + E).
        @inlinable
        public func longestPath<Weight: AdditiveArithmetic & Comparable>(
            weight: CostDefinition<Self, Weight>
        ) -> Path<VertexDescriptor, EdgeDescriptor>? {
            topologicalSort(using: .kahn()).longestPath(in: self, weight: weight)
        }
    }

    extension TopologicalSortResult {
        /// Computes the critical path in the original, unchanged graph without sorting again.
        /// Returns nil for an empty or cyclic order.
        @inlinable
        public func longestPath<G: IncidenceGraph & VertexListGraph, Weight: AdditiveArithmetic & Comparable>(
            in graph: G,
            weight: CostDefinition<G, Weight>
        ) -> Path<Vertex, G.EdgeDescriptor>? where G.VertexDescriptor == Vertex {
            guard isValid, var end = sortedVertices.first else { return nil }
            var search = DAGPathLabels<Vertex, G.EdgeDescriptor, Weight>()
            for vertex in sortedVertices {
                guard !graph.hasRunOut else { return nil }
                // A path can start anywhere, so never extend one that costs more than it has gained.
                search.restartIfNegative(at: vertex)
                if search.total(at: vertex) > search.total(at: end) { end = vertex }
                for edge in graph.outgoingEdges(of: vertex) {
                    guard let next = graph.destination(of: edge) else { continue }
                    search.relax(edge, from: vertex, to: next, weight: weight.costToExplore(edge, graph), preferring: { $0 > $1 })
                }
            }
            return search.path(to: end)
        }
    }
#endif
