#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    /// A strategy that can bound the actual distance traveled from the source.
    public protocol CostLimitConfigurable {
        /// The accumulated distance, independent of the queue priority.
        associatedtype Weight: AdditiveArithmetic & Comparable

        /// Keeps routes at or below a nonnegative limit. Repeated limits take the smaller value.
        func withinCost(_ limit: Weight) -> Self
    }
#endif
