// Printing a visit shows where the search is. The synthesized text would list every label stored so far.

extension BreadthFirstSearchVisits.Visit: CustomStringConvertible {
    /// The vertex and its number of steps from the source, such as `B (2)`.
    public var description: String { "\(currentVertex) (\(depth()))" }
}

extension DepthFirstSearchVisits.Visit: CustomStringConvertible {
    /// The vertex and its depth in the search tree, such as `B (2)`.
    public var description: String { "\(currentVertex) (\(depth()))" }
}

extension MultiSourceVisits.Visit: CustomStringConvertible {
    /// The vertex, its distance and the nearest source, such as `B (2) from A`.
    public var description: String { "\(currentVertex) (\(settledDistance)) from \(origin)" }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_PATHFINDING
    extension DijkstraVisits.Visit: CustomStringConvertible {
        /// The vertex and its distance from the source, such as `B (4)`.
        public var description: String { "\(currentVertex) (\(currentDistance()))" }
    }

    extension AStarVisits.Visit: CustomStringConvertible {
        /// The vertex and its distance from the source, such as `B (4)`.
        public var description: String { "\(currentVertex) (\(currentDistance()))" }
    }

    extension DialVisits.Visit: CustomStringConvertible {
        /// The vertex and its distance from the source, such as `B (4)`.
        public var description: String { "\(currentVertex) (\(settledDistance))" }
    }
#endif
