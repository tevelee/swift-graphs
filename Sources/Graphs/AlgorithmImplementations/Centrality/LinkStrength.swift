#if !GRAPHS_USES_TRAITS || GRAPHS_ANALYSIS
    extension CostDefinition where Cost == Double {
        /// Relationship strengths are finite and nonnegative. Read once per incidence.
        @usableFromInline
        func strength(of edge: Graph.EdgeDescriptor, in graph: Graph) -> Double {
            let value = costToExplore(edge, graph)
            precondition(value.isFinite && value >= 0, "Link strengths must be finite and nonnegative")
            return value
        }
    }
#endif
