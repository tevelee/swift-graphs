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

extension DFSSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth. A finished vertex is not reopened on a shorter route.
    public func withinDepth(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
    }
}

extension DFSOrderedSearch: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth. A finished vertex is not reopened on a shorter route.
    public func withinDepth(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
    }
}

extension DFSTraversal: TraversalConfigurable {
    /// Checks the endpoints of each candidate tree edge.
    public func allowingTraversal(_ predicate: @escaping (Graph.VertexDescriptor, Graph.VertexDescriptor) -> Bool) -> Self {
        allowingTraversal { predicate($0.from, $0.to) }
    }

    /// Bounds the DFS tree depth. A finished vertex is not reopened on a shorter route.
    public func withinDepth(_ maximum: UInt) -> Self {
        allowingTraversal { $0.context.depth() < maximum }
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
            if let allows {
                copy.allows = { allows($0, $1) && predicate($0, $1) }
            } else {
                copy.allows = predicate
            }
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
