/// DFS-based algorithm for checking if a graph is cyclic.
public struct DepthFirstCyclicProperty<Graph: IncidenceGraph & VertexListGraph>: Sendable where Graph.VertexDescriptor: Hashable {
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
        guard let observation else { return graph.firstCycleEdge() != nil }

        // Explicit observers receive every classification and finish in the current tree.
        var hasCycle = false
        let tracking = graph.observingCycleEdges(observation) { _ in hasCycle = true }
        var forest = DepthFirstSearchVisits<Graph>.Forest(graph: graph, observation: tracking)
        guard !forest.cancellation.hasRunOut else { return false }
        let roots = graph.vertices()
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

extension IncidenceGraph where Self: VertexListGraph, VertexDescriptor: Hashable {
    @inlinable
    func firstCycleEdge(
        onStep: (DepthFirstSearchVisits<Self>.Forest.Step) -> Void = { _ in }
    ) -> (target: VertexDescriptor, edge: EdgeDescriptor, depth: Int)? {
        // Checking opposite incidences may save the only vertex listing.
        // Open the roots after the check so DFS uses the retained copy.
        let firstIncidence = unusedUndirectedEdgeFilter()
        guard !hasRunOut else { return nil }
        return firstCycleEdge(roots: vertices(), firstIncidence: firstIncidence, onStep: onStep)
    }

    /// Stream rows until the first back edge that closes a cycle. The path query
    /// keeps the current ancestry, while decision queries need only the closing edge.
    @inlinable
    func firstCycleEdge(
        roots: some Sequence<VertexDescriptor>,
        firstIncidence: ((EdgeDescriptor) -> Bool)?,
        onStep: (DepthFirstSearchVisits<Self>.Forest.Step) -> Void = { _ in }
    ) -> (target: VertexDescriptor, edge: EdgeDescriptor, depth: Int)? {
        var forest = DepthFirstSearchVisits<Self>.Forest(graph: self, observation: nil)
        guard !forest.cancellation.hasRunOut else { return nil }
        var closing: (VertexDescriptor, EdgeDescriptor, Int)?
        var iterator = roots.makeIterator()
        while !forest.cancellation.hasRunOut, let root = iterator.next() {
            guard !forest.cancellation.hasRunOut else { return nil }
            guard forest.startTree(at: root) else { continue }
            while let step = forest.advance(
                untilBackEdge: { target, edge, depth in
                    guard firstIncidence?(edge) != false else { return false }
                    closing = (target, edge, depth)
                    return true
                },
                allowing: { _, _, edge in
                    // Ignore the return along this occurrence of an undirected tree edge.
                    _ = firstIncidence?(edge)
                    return true
                }
            ) {
                onStep(step)
            }
            guard !forest.cancellation.hasRunOut else { return nil }
            if let closing { return closing }
        }
        return nil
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
