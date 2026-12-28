#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Collapses each strongly connected component into one vertex, which always gives an acyclic graph.
        ///
        /// Use it to work with a graph that has cycles as if it had none. Vertices that depend on each other end
        /// up together, and the result can be sorted or split into generations.
        ///
        /// ```swift
        /// let clusters = imports.condensation()
        /// for key in clusters.topologicalSort().sortedVertices {
        ///     print(clusters[key] ?? [])  // The modules that import each other
        /// }
        /// ```
        ///
        /// Tarjan and Kosaraju read the vertex list and each outgoing row once. Each source
        /// contributes its crossing edges on first appearance, in row order, including parallel edges.
        /// Kosaraju uses the graph's incoming rows when available and builds them during
        /// the first pass otherwise. A custom algorithm receives this graph directly, so its
        /// vertex list and outgoing rows must remain available for the grouping pass.
        ///
        /// - Parameter algorithm: The algorithm that finds the components.
        /// - Returns: A graph keyed by the index of each component in the algorithm's result. The value of a vertex holds
        ///   the members of its component. The value of an edge holds every original edge between the two components.
        /// - Complexity: O(V + E) in addition to finding the components.
        @inlinable
        public func condensation(
            using algorithm: some StronglyConnectedComponentsAlgorithm<Self>
        ) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
            condense(self, using: algorithm)
        }

        /// Collapses each strongly connected component into one vertex, using Tarjan's algorithm to find the components.
        ///
        /// - Returns: An acyclic graph of components. See ``condensation(using:)`` for its contents.
        /// - Complexity: O(V + E).
        @inlinable
        public func condensation() -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
            TarjanRun(on: self).condensation(observation: nil)
        }
    }

    extension StronglyConnectedComponentsResult {
        /// Aggregates original edges between strong components without collecting edge arrays.
        @inlinable
        public func condensation<G: IncidenceGraph & VertexListGraph, Value>(
            in graph: G,
            initialEdgeValue: @autoclosure () -> Value,
            accumulate: (inout Value, G.EdgeDescriptor) -> Void
        ) -> KeyedGraph<Int, [Vertex], Value> where G.VertexDescriptor == Vertex {
            graph.quotient(by: partition, initialEdgeValue: initialEdgeValue(), accumulate: accumulate)
        }

        /// Collapses this saved partition in its original graph without finding the components again.
        @inlinable
        public func condensation<G: IncidenceGraph & VertexListGraph>(in graph: G) -> KeyedGraph<Int, [Vertex], [G.EdgeDescriptor]>
        where G.VertexDescriptor == Vertex {
            graph.quotient(by: partition)
        }
    }
#endif
