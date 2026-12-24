#if !GRAPHS_USES_TRAITS || GRAPHS_CONNECTIVITY
    extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
        /// Finds a few edges whose removal leaves no cycle.
        ///
        /// Use it to untangle modules that import each other, or to sort a graph with a few mistakes in it.
        ///
        /// ```swift
        /// let cut = Set(modules.edgesBreakingCycles())
        /// let layers = modules.filterEdges { !cut.contains($0) }.topologicalGenerations()
        /// ```
        ///
        /// Every edge in the result is needed: putting any one back creates a cycle. Where up to 12 vertices reach each other, no
        /// smaller result exists. Finding the smallest one is impractical for larger groups, so they get a good one.
        ///
        /// - Precondition: The graph is directed. For an undirected graph, keep the edges of a `minimumSpanningForest(weight:)`.
        /// - Returns: The edges to remove, in outgoing order. It includes every loop, and all parallel edges between two vertices.
        @inlinable
        public func edgesBreakingCycles() -> [EdgeDescriptor] {
            edgesBreakingCycles(weight: .unit)
        }

        /// Finds cheap edges whose removal leaves no cycle.
        ///
        /// The weight says how much you would like to keep an edge, such as the number of places that use an import.
        ///
        /// ```swift
        /// let cut = imports.edgesBreakingCycles(weight: .value)
        /// ```
        ///
        /// Every edge in the result is needed: putting any one back creates a cycle. Where up to 12 vertices reach each other, no
        /// cheaper result exists. Finding the cheapest one is impractical for larger groups, so they get a good one.
        ///
        /// - Parameter weight: The cost of removing each edge. Mark weights of a signed type with ``CostDefinition/nonnegative(_:)``.
        /// - Precondition: The graph is directed. For an undirected graph, keep the edges of a `minimumSpanningForest(weight:)`.
        /// - Returns: The edges to remove, in outgoing order. It includes every loop, and all parallel edges between two vertices.
        @inlinable
        public func edgesBreakingCycles<Weight: NonnegativeWeight>(weight: CostDefinition<Self, Weight>) -> [EdgeDescriptor] {
            precondition(!isUndirected, "This finds directed cycles. For an undirected graph, keep the edges of a 'minimumSpanningForest(weight:)'.")
            let cancellation = GraphCancellation(Self.self)
            let components = stronglyConnectedComponents(using: .tarjan())
            // Number the vertices within their component. An edge between two components is never on a cycle.
            var numbers: [VertexDescriptor: Int] = [:]
            for component in components.components where component.count > 1 {
                for (number, vertex) in component.enumerated() { numbers[vertex] = number }
            }
            var inside: [(edge: EdgeDescriptor, component: Int, source: Int, destination: Int)] = []
            // The result has no cost, so sums that do not fit the weight type must not stop it.
            var cutters: [Int: CycleCutter<RelaxationDistance<Weight.Distance>>] = [:]
            for vertex in vertices() {
                guard !cancellation.hasRunOut, let component = components.vertexToComponent[vertex] else { return [] }
                let source = numbers[vertex] ?? 0
                for edge in outgoingEdges(of: vertex) {
                    guard let target = destination(of: edge), components.vertexToComponent[target] == component else { continue }
                    let destination = numbers[target] ?? 0
                    inside.append((edge, component, source, destination))
                    guard source != destination else { continue }
                    let size = components.components[component].count
                    cutters[component, default: CycleCutter(vertexCount: size)]
                        .add(from: source, to: destination, weight: RelaxationDistance(weight.costToExplore(edge, self).distance))
                }
            }
            let cuts = cutters.mapValues { (cutter: $0, links: $0.cut(cancellation)) }
            guard !cancellation.hasRunOut else { return [] }
            return inside.filter { edge in
                guard edge.source != edge.destination, let (cutter, links) = cuts[edge.component] else { return true }
                return links.contains(cutter.link(from: edge.source, to: edge.destination))
            }.map(\.edge)
        }
    }
#endif
