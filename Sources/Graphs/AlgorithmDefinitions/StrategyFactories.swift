// A factory belongs to the operations that accept its strategy. Sharing the
// declaration keeps shorthand unambiguous in generic protocol compositions.
// Marker protocols add no witnesses. A downstream conditional conformance
// can continue to name just the algorithm protocol it implements.

/// Breadth-first search for visits, traversals, paths, distances and path counts.
@_marker public protocol BreadthFirstSearchFactories {}

/// Searches that settle minimum costs in nondecreasing order.
@_marker public protocol SettledSearchFactories: BreadthFirstSearchFactories {}

/// Heuristic searches for visits or a single goal.
@_marker public protocol HeuristicSearchFactories {}

/// Shortest paths and distances that support negative edge costs.
@_marker public protocol RelaxationFactories {}

/// Shortest and longest paths and distance maps on acyclic graphs.
@_marker public protocol AcyclicPathFactories {}

/// Depth-limited passes for lazy searches and eager traversals.
@_marker public protocol IterativeDeepeningFactories {}

/// Paths and cycles that use each edge exactly once.
@_marker public protocol EulerianFactories {}

/// Paths and cycles that visit each vertex exactly once.
@_marker public protocol HamiltonianFactories {}

// Each wrapper can satisfy several independent protocols under different
// conditions. Give their common markers a single conformance.
extension ObservedAlgorithm: SettledSearchFactories, HeuristicSearchFactories, RelaxationFactories, AcyclicPathFactories,
    IterativeDeepeningFactories, EulerianFactories, HamiltonianFactories
{}
extension WithGoal: SettledSearchFactories, HeuristicSearchFactories, RelaxationFactories, AcyclicPathFactories {}

#if GRAPHS_USES_TRAITS
    extension DisabledAlgorithm: SettledSearchFactories, HeuristicSearchFactories, RelaxationFactories, AcyclicPathFactories,
        IterativeDeepeningFactories, EulerianFactories, HamiltonianFactories
    {}
#endif
