extension BreadthFirstSearch: TraversalConfigurable {
    /// Allows discovery through at most this many edges from the source.
    /// Boundary vertices are still examined and their outgoing candidates rejected.
    @inlinable
    public func withinHops(_ maximum: Int) -> Self {
        precondition(maximum >= 0, "A number of hops cannot be negative")
        return addingCandidateRule { $0.context.depth() < maximum }
    }
}

/// Determines when a bounded depth-first search can reopen a finished vertex.
public enum DepthFirstRevisitPolicy: Sendable {
    /// Keep a vertex closed after its first visit.
    case never
    /// Reopen a vertex only when its new depth is strictly smaller.
    case whenShallower
}

extension DepthFirstSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth, preserving the current revisit policy (initially `.never`).
    @inlinable
    public func withinDepth(_ maximum: Int) -> Self {
        precondition(maximum >= 0, "A depth cannot be negative")
        return allowingTraversal { $0.context.depth() < maximum }
    }

    /// Bounds the tree depth and selects when to reopen finished vertices.
    /// Each reopening yields another visit with its own path and spends another unit of the search budget.
    /// Repeated limits use the smallest depth and the last explicit revisit policy.
    @inlinable
    public func withinDepth(_ maximum: Int, revisiting policy: DepthFirstRevisitPolicy) -> Self {
        precondition(maximum >= 0, "A depth cannot be negative")
        let limit = min(reopeningDepth ?? maximum, maximum)
        var copy = self
        switch policy {
            case .never:
                copy.reopeningDepth = nil
                return copy.withinDepth(limit)
            case .whenShallower:
                copy.reopeningDepth = limit
                return copy
        }
    }
}

extension OrderedDepthFirstSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth, preserving the current revisit policy (initially `.never`).
    @inlinable
    public func withinDepth(_ maximum: Int) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum)
        return copy
    }

    /// Bounds the tree depth and selects when to reopen finished vertices.
    /// Each vertex appears once in the specified order, even when it reopens.
    @inlinable
    public func withinDepth(_ maximum: Int, revisiting policy: DepthFirstRevisitPolicy) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum, revisiting: policy)
        return copy
    }
}

extension IterativelyDeepeningDepthFirstSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    @inlinable
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension WeightedSearchConfiguration {
        @inlinable
        func allowingTraversal(_ predicate: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            if let allows {
                copy.allows = cancellation.appendingRule(predicate, to: allows)
            } else {
                copy.allows = predicate
            }
            return copy
        }
    }

    extension Dijkstra: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        @inlinable
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension UniformCostSearch: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        @inlinable
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension AStar: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        @inlinable
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

#endif
