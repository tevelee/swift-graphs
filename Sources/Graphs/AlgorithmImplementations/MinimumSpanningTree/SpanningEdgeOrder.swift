#if !GRAPHS_USES_TRAITS || GRAPHS_OPTIMIZATION
    extension GraphCancellation {
        /// Only a custom tie order needs an equality check. Weight comparisons
        /// can themselves cancel before another comparison or a tie callback.
        @inlinable
        func prefersSpanningEdge<Edge, Weight: Comparable>(
            _ first: Edge,
            weight lhs: Weight,
            over second: Edge,
            weight rhs: Weight,
            breakingTiesBy tieBreak: ((Edge, Edge) -> Bool)?
        ) -> Bool {
            if let tieBreak {
                let tied = lhs == rhs
                guard !hasRunOut else { return false }
                if tied { return tieBreak(first, second) }
            }
            return lhs < rhs
        }
    }
#endif
