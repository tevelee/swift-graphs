/// Remaining work belongs to one iterator. Copies of the strategy keep their original budget.
@usableFromInline
struct SearchBudget {
    @usableFromInline var remaining: Int?

    @inlinable init() {}

    @inlinable
    mutating func limit(to count: Int) {
        precondition(count >= 0)
        remaining = min(remaining ?? count, count)
    }

    @inlinable mutating func take() -> Bool {
        guard let remaining else { return true }
        guard remaining > 0 else { return false }
        self.remaining = remaining - 1
        return true
    }
}

extension BreadthFirstSearch: DiscoveryLimitConfigurable, ExpansionLimitConfigurable {
    /// Stops discovering vertices at the limit and drains the queue without reading more outgoing edges.
    @inlinable
    public func stoppingAfterDiscovering(_ limit: Int) -> Self {
        precondition(limit >= 0)
        var copy = self
        copy.discoveryLimit = min(discoveryLimit ?? limit, limit)
        return copy
    }

    /// Stops before examining the next queued vertex once the expansion budget is spent.
    @inlinable
    public func stoppingAfterExpanding(_ limit: Int) -> Self {
        var copy = self
        copy.expansions.limit(to: limit)
        return copy
    }
}

extension DepthFirstSearch: DiscoveryLimitConfigurable, ExpansionLimitConfigurable {
    /// Finishes the active DFS stack once the discovery budget is spent.
    @inlinable
    public func stoppingAfterDiscovering(_ limit: Int) -> Self {
        var copy = self
        copy.budget.limit(to: limit)
        return copy
    }

    /// DFS examines each vertex immediately on discovery, so the two budgets coincide.
    @inlinable
    public func stoppingAfterExpanding(_ limit: Int) -> Self {
        stoppingAfterDiscovering(limit)
    }
}

extension OrderedDepthFirstSearch: DiscoveryLimitConfigurable, ExpansionLimitConfigurable {
    /// Finishes the active DFS stack once the discovery budget is spent.
    @inlinable
    public func stoppingAfterDiscovering(_ limit: Int) -> Self {
        var copy = self
        copy.base = base.stoppingAfterDiscovering(limit)
        return copy
    }

    /// DFS examines each vertex immediately on discovery, so the two budgets coincide.
    @inlinable
    public func stoppingAfterExpanding(_ limit: Int) -> Self {
        stoppingAfterDiscovering(limit)
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension Dijkstra: ExpansionLimitConfigurable {
        /// Limits vertex examinations per iterator. Stale queue entries do not spend the budget.
        @inlinable
        public func stoppingAfterExpanding(_ limit: Int) -> Self {
            var copy = self
            copy.configuration.expansions.limit(to: limit)
            return copy
        }
    }

    extension UniformCostSearch: ExpansionLimitConfigurable {
        /// Limits vertex examinations per iterator. Stale queue entries do not spend the budget.
        @inlinable
        public func stoppingAfterExpanding(_ limit: Int) -> Self {
            var copy = self
            copy.configuration.expansions.limit(to: limit)
            return copy
        }
    }

    extension AStar: ExpansionLimitConfigurable {
        /// Limits vertex examinations per iterator. Stale queue entries do not spend the budget.
        @inlinable
        public func stoppingAfterExpanding(_ limit: Int) -> Self {
            var copy = self
            copy.configuration.expansions.limit(to: limit)
            return copy
        }
    }
#endif
