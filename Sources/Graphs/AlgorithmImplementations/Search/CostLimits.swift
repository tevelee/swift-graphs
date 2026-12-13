#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension WeightedSearchConfiguration {
        mutating func limitCost(to limit: EdgeWeight.Distance) {
            precondition(limit >= .zero)
            maximumCost = min(maximumCost ?? limit, limit)
        }
    }

    extension DijkstraSearch: CostLimitConfigurable {
        /// Bounds the traveled distance, including zero-cost continuations at the limit.
        public func withinCost(_ limit: Weight) -> Self {
            var copy = self
            copy.configuration.limitCost(to: limit)
            return copy
        }
    }

    extension DijkstraShortestPathAlgorithm: CostLimitConfigurable {
        /// Bounds the traveled distance, including zero-cost continuations at the limit.
        public func withinCost(_ limit: Weight) -> Self {
            var copy = self
            copy.configuration.limitCost(to: limit)
            return copy
        }
    }

    extension UniformCostSearchAlgorithm: CostLimitConfigurable {
        /// Bounds the traveled distance, including zero-cost continuations at the limit.
        public func withinCost(_ limit: Weight) -> Self {
            var copy = self
            copy.configuration.limitCost(to: limit)
            return copy
        }
    }

    extension AStarSearch: CostLimitConfigurable {
        /// Bounds the traveled distance, including zero-cost continuations at the limit.
        public func withinCost(_ limit: Weight) -> Self {
            var copy = self
            copy.configuration.limitCost(to: limit)
            return copy
        }
    }

    extension AStarShortestPathAlgorithm: CostLimitConfigurable {
        /// Bounds the traveled distance, including zero-cost continuations at the limit.
        public func withinCost(_ limit: Weight) -> Self {
            var copy = self
            copy.configuration.limitCost(to: limit)
            return copy
        }
    }
#endif
