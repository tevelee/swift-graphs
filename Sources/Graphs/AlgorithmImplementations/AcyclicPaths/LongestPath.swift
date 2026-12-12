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
            guard let region = RouteRegion(in: self, from: source, to: destination), !region.order.isEmpty else { return nil }
            var search = LongestPathSearch<VertexDescriptor, EdgeDescriptor, Weight>()
            for vertex in region.order {
                guard !hasRunOut else { return nil }
                for (edge, next) in region.outgoing[vertex, default: []] {
                    guard !hasRunOut else { return nil }
                    search.relax(edge, from: vertex, to: next, weight: weight.costToExplore(edge, self))
                }
            }
            return search.path(to: destination)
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
            let sort = topologicalSort(using: .kahn())
            guard sort.isValid, var end = sort.sortedVertices.first else { return nil }
            var search = LongestPathSearch<VertexDescriptor, EdgeDescriptor, Weight>()
            for vertex in sort.sortedVertices {
                guard !hasRunOut else { return nil }
                // A path can start anywhere, so never extend one that costs more than it has gained.
                search.restartIfNegative(at: vertex)
                if search.total(at: vertex) > search.total(at: end) { end = vertex }
                for edge in outgoingEdges(of: vertex) {
                    guard let next = destination(of: edge) else { continue }
                    search.relax(edge, from: vertex, to: next, weight: weight.costToExplore(edge, self))
                }
            }
            return search.path(to: end)
        }
    }

    /// The heaviest known route to each vertex, filled in by visiting vertices in topological order.
    @usableFromInline
    struct LongestPathSearch<Vertex: Hashable, Edge, Weight: AdditiveArithmetic & Comparable> {
        @usableFromInline var best: [Vertex: (total: Weight, via: (edge: Edge, source: Vertex)?)] = [:]

        @inlinable
        init() {}

        @inlinable
        func total(at vertex: Vertex) -> Weight {
            best[vertex]?.total ?? .zero
        }

        @inlinable
        mutating func restartIfNegative(at vertex: Vertex) {
            if total(at: vertex) < .zero { best[vertex] = nil }
        }

        @inlinable
        mutating func relax(_ edge: Edge, from source: Vertex, to destination: Vertex, weight: Weight) {
            let candidate = total(at: source) + weight
            if let known = best[destination], known.total >= candidate { return }
            best[destination] = (candidate, (edge, source))
        }

        @inlinable
        func path(to destination: Vertex) -> Path<Vertex, Edge> {
            var vertices = [destination]
            var edges: [Edge] = []
            var current = destination
            while let step = best[current]?.via {
                edges.append(step.edge)
                vertices.append(step.source)
                current = step.source
            }
            return Path(source: current, destination: destination, vertices: vertices.reversed(), edges: edges.reversed())
        }
    }
#endif
