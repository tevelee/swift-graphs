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
        guard !graph.hasRunOut else { return false }
        return isCyclic(in: graph, roots: graph.vertices(), observation: observation)
    }

    @inlinable
    func isCyclic(
        in graph: Graph,
        roots: some Sequence<Graph.VertexDescriptor>,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        guard !graph.hasRunOut else { return false }
        var hasCycle = false
        let tracking = graph.observingCycleEdges(observation) { _ in hasCycle = true }
        var forest = DepthFirstSearch<Graph>.Forest(graph: graph, observation: tracking)
        guard !forest.cancellation.hasRunOut else { return false }
        var iterator = roots.makeIterator()
        while !forest.cancellation.hasRunOut, let root = iterator.next() {
            guard !forest.cancellation.hasRunOut else { return false }
            if forest.startTree(at: root) {
                while forest.advance(allowing: { _, _, _ in true }) != nil {}
            }
            if hasCycle { break }
        }
        return hasCycle && !forest.cancellation.hasRunOut
    }
}

extension IncidenceGraph where VertexDescriptor: Hashable {
    /// Pass each tree edge through the identity filter before classifying a later
    /// back edge. Returning along a tree edge does not close an undirected cycle.
    @inlinable
    func observingCycleEdges(
        _ observation: AlgorithmObservation<DepthFirstSearch<Self>.Event>? = nil,
        onCycle: @escaping (EdgeDescriptor) -> Void
    ) -> AlgorithmObservation<DepthFirstSearch<Self>.Event> {
        let cancellation = GraphCancellation(Self.self)
        let firstIncidence = unusedUndirectedEdgeFilter()
        return .init { event in
            switch event {
                case .treeEdgeTraversed(let edge):
                    _ = firstIncidence?(edge)
                    guard !cancellation.hasRunOut else { return }
                case .backEdgeTraversed(let edge):
                    guard firstIncidence?(edge) != false, !cancellation.hasRunOut else { return }
                    onCycle(edge)
                default:
                    break
            }
            observation?.receive(event)
        }
    }
}
