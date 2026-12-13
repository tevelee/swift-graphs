extension BFSSearch: TraversalConfigurable {
    /// Allows discovery through at most this many edges from the source.
    /// Boundary vertices are still examined and their outgoing candidates rejected.
    public func withinHops(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
    }
}

extension BFSTraversal: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Includes vertices at most this many steps from the source.
    public func withinHops(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
    }
}

/// Determines when a bounded depth-first search can reopen a finished vertex.
public enum DFSRevisitPolicy: Sendable {
    /// Keep a vertex closed after its first visit.
    case never
    /// Reopen a vertex only when its new depth is strictly smaller.
    case whenShallower
}

extension DFSSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth, preserving the current revisit policy (initially `.never`).
    public func withinDepth(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
    }

    /// Bounds the tree depth and selects when to reopen finished vertices.
    /// Each reopening yields another visit with its own path and spends another unit of the search budget.
    /// Repeated limits use the smallest depth and the last explicit revisit policy.
    public func withinDepth(_ maximum: UInt, revisiting policy: DFSRevisitPolicy) -> Self {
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

extension DFSOrderedSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth, preserving the current revisit policy (initially `.never`).
    public func withinDepth(_ maximum: UInt) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum)
        return copy
    }

    /// Bounds the tree depth and selects when to reopen finished vertices.
    /// Each vertex appears once in the specified order, even when it reopens.
    public func withinDepth(_ maximum: UInt, revisiting policy: DFSRevisitPolicy) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum, revisiting: policy)
        return copy
    }
}

extension DFSTraversal: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth, preserving the current revisit policy (initially `.never`).
    public func withinDepth(_ maximum: UInt) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum)
        return copy
    }

    /// Bounds the tree depth and selects when to reopen finished vertices.
    /// With `.whenShallower`, the result lists distinct vertices and every tree edge used to discover or reopen them.
    public func withinDepth(_ maximum: UInt, revisiting policy: DFSRevisitPolicy) -> Self {
        var copy = self
        copy.base = base.withinDepth(maximum, revisiting: policy)
        return copy
    }
}

extension DepthLimitedDFSTraversal: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }
}

extension IterativelyDeepeningDFSSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }
}

extension IterativelyDeepeningDFSTraversal: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension WeightedSearchConfiguration {
        func allowingTraversal(_ predicate: @escaping (G.VertexDescriptor, G.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.policy = policy?.allowing(predicate) ?? TraversalPolicy(predicate)
            return copy
        }
    }

    extension DijkstraSearch: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension DijkstraShortestPathAlgorithm: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension UniformCostSearchAlgorithm: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension AStarSearch: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }

    extension AStarShortestPathAlgorithm: TraversalConfigurable {
        /// Rejects disallowed steps before reading their edge weights.
        public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
            var copy = self
            copy.configuration = configuration.allowingTraversal(predicate)
            return copy
        }
    }
#endif
