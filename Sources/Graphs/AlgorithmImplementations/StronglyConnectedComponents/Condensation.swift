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
        /// - Parameter algorithm: The algorithm that finds the components.
        /// - Returns: A graph keyed by the index of each component in the algorithm's result. The value of a vertex holds
        ///   the members of its component. The value of an edge holds every original edge between the two components.
        /// - Complexity: O(V + E) in addition to finding the components.
        @inlinable
        public func condensation(
            using algorithm: some StronglyConnectedComponentsAlgorithm<Self>
        ) -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
            let components = algorithm.stronglyConnectedComponents(in: self).components
            var condensed = KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]>()
            var component: [VertexDescriptor: Int] = [:]
            for (key, members) in components.enumerated() {
                condensed[key] = members
                for vertex in members { component[vertex] = key }
            }

            var connections: [Pair<Int, Int>: KeyedEdge<Int>] = [:]
            for vertex in vertices() {
                for edge in outgoingEdges(of: vertex) {
                    guard let source = component[vertex], let destination = destination(of: edge).flatMap({ component[$0] }),
                        source != destination
                    else { continue }
                    let endpoints = Pair(source, destination)
                    if let connection = connections[endpoints] {
                        condensed[connection].append(edge)
                    } else {
                        connections[endpoints] = condensed.addEdge(from: source, to: destination, value: [edge])
                    }
                }
            }
            return condensed
        }

        /// Collapses each strongly connected component into one vertex, using Tarjan's algorithm to find the components.
        ///
        /// - Returns: An acyclic graph of components. See ``condensation(using:)`` for its contents.
        /// - Complexity: O(V + E).
        @inlinable
        public func condensation() -> KeyedGraph<Int, [VertexDescriptor], [EdgeDescriptor]> {
            condensation(using: .tarjan())
        }
    }
#endif
