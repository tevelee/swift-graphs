/// Standard implementation of Ore's theorem for Hamiltonian cycles.
public struct StandardOrePropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph> where Graph.VertexDescriptor: Hashable {
    public typealias Event = OreProperty<Graph>.Event

    /// Creates a new standard Ore property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph satisfies Ore's theorem for Hamiltonian cycles.
    ///
    /// Arcs keep their direction, so this is the directed form of the theorem (Woodall): wherever
    /// the arc from u to v is missing, u's distinct successors plus v's distinct predecessors must
    /// number at least n. Loops and parallel arcs do not count. On a graph that stores each
    /// undirected edge in both directions, this is Ore's condition that the neighbor counts of any
    /// two non-adjacent vertices sum to at least n.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of algorithm progress.
    /// - Returns: `true` if the graph satisfies Ore's theorem, `false` otherwise
    @inlinable
    public func satisfiesOre(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        let n = graph.vertexCount

        // Ore's theorem requires at least 3 vertices
        guard n >= 3 else {
            observation?.receive(.insufficientVertexCount(n))
            return false
        }

        let vertices = Array(graph.vertices())
        observation?.receive(.vertexCountChecked(n))

        let successors = vertices.map { Set(graph.successors(of: $0)).subtracting([$0]) }
        let predecessorCounts = vertices.map { Set(graph.predecessors(of: $0)).subtracting([$0]).count }

        // Check both directions of every pair; each missing arc needs enough distinct neighbors
        for i in 0 ..< vertices.count {
            for j in (i + 1) ..< vertices.count {
                let forward = successors[i].contains(vertices[j])
                let backward = successors[j].contains(vertices[i])
                observation?.receive(.vertexPairChecked(vertices[i], vertices[j], adjacent: forward && backward))

                for (from, to, joined) in [(i, j, forward), (j, i, backward)] where !joined {
                    let u = vertices[from]
                    let v = vertices[to]
                    let degreeSum = successors[from].count + predecessorCounts[to]
                    observation?.receive(.degreeSumChecked(u, v, sum: degreeSum, required: n))

                    if degreeSum < n {
                        observation?.receive(.degreeSumTooLow(u, v, sum: degreeSum, required: n))
                        return false
                    }
                }
            }
        }

        return true
    }
}
