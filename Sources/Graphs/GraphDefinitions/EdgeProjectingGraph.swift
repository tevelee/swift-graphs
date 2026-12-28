/// A graph in which every live edge represents a single edge of a base graph.
///
/// Use this capability to reuse a cost that needs the original graph, including
/// properties or vertices hidden by a view. Conform only when each edge has
/// an unambiguous base edge.
public protocol EdgeProjectingGraph<VertexDescriptor, EdgeDescriptor>: Graph {
    /// The graph that supplies the original edges.
    associatedtype BaseGraph: Graph
    /// The current base graph.
    var base: BaseGraph { get }
    /// The original descriptor for a live edge of this graph.
    func baseEdge(for edge: EdgeDescriptor) -> BaseGraph.EdgeDescriptor
}

extension EdgeProjectingGraph where EdgeDescriptor == BaseGraph.EdgeDescriptor {
    /// Reuses the descriptor when the view preserves edge identity.
    @inlinable public func baseEdge(for edge: EdgeDescriptor) -> BaseGraph.EdgeDescriptor { edge }
}

extension EdgeProjectingGraph {
    /// Reads the cost of each original edge in the base of the graph being queried.
    /// The projection does not cache or eagerly evaluate any costs.
    /// If you memoize the projected costs, temporary misses during a settled
    /// search callback are retried on the next read.
    @inlinable
    public func costFromBase<Cost>(_ cost: CostDefinition<BaseGraph, Cost>) -> CostDefinition<Self, Cost> {
        .init(canMemoize: cost.canMemoize) { [read = cost.costToExplore] edge, graph in
            read(graph.baseEdge(for: edge), graph.base)
        }
    }
}

extension BipartiteGraphView: EdgeProjectingGraph {}
extension CancellableGraphView: EdgeProjectingGraph {}
extension ComputedEdgePropertyGraph: EdgeProjectingGraph {}
extension ComputedVertexPropertyGraph: EdgeProjectingGraph {}
extension DAGView: EdgeProjectingGraph {}
extension FilteredGraphView: EdgeProjectingGraph {}
extension ForestIndex: EdgeProjectingGraph {}
extension IncomingEdgeIndex: EdgeProjectingGraph {}
extension IndexedRootedTree: EdgeProjectingGraph {}
extension IndexedTree: EdgeProjectingGraph {}
extension InducedSubgraph: EdgeProjectingGraph {}
extension MemoizedGraph: EdgeProjectingGraph {}
extension MinimumSpanningForest: EdgeProjectingGraph {}
extension MinimumSpanningTree: EdgeProjectingGraph {}
extension MirroredBinaryForest: EdgeProjectingGraph {}
extension OrderedIncidences: EdgeProjectingGraph {}
extension ReversedGraphView: EdgeProjectingGraph {}
extension SelectedEdges: EdgeProjectingGraph {}

extension UndirectedGraphView: EdgeProjectingGraph {
    /// Both orientations project to the same original edge.
    @inlinable public func baseEdge(for edge: EdgeDescriptor) -> BaseGraph.EdgeDescriptor { edge.base }
}

#if !GRAPHS_USES_TRAITS || GRAPHS_DERIVED_GRAPHS
    extension StateExpandedGraphView: EdgeProjectingGraph {
        /// Returns the edge that induced this transition, independent of the current state.
        @inlinable public func baseEdge(for edge: EdgeDescriptor) -> BaseGraph.EdgeDescriptor { edge.edge }
    }
#endif
