/// DFS-based algorithm for checking if a graph is cyclic.
public struct DFSCyclicPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph> where Graph.VertexDescriptor: Hashable {
    public typealias Event = DepthFirstSearch<Graph>.Event

    /// Creates a new DFS-based cyclic property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph is cyclic using DFS.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of the algorithm progress
    /// - Returns: `true` if the graph is cyclic, `false` otherwise
    @inlinable
    public func isCyclic(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        let firstIncidence = graph.unusedUndirectedEdgeFilter()
        var hasCycle = false
        let tracking = AlgorithmObservation<Event> { event in
            switch event {
                case .treeEdgeTraversed(let edge):
                    _ = firstIncidence?(edge)
                case .backEdgeTraversed(let edge):
                    guard firstIncidence?(edge) != false else { return }
                    hasCycle = true
                default:
                    break
            }
            observation?.receive(event)
        }
        var forest = DepthFirstSearch<Graph>.Forest(graph: graph, observation: tracking)
        for root in graph.vertices() {
            if forest.startTree(at: root) {
                while forest.advance(allowing: { _, _, _ in true }) != nil {}
            }
            if hasCycle { break }
        }
        return hasCycle
    }
}
