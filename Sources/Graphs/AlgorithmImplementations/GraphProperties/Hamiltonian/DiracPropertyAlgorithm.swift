/// Standard implementation of Dirac's theorem for Hamiltonian cycles.
public struct StandardDiracPropertyAlgorithm<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph> where Graph.VertexDescriptor: Hashable {
    public typealias Event = DiracProperty<Graph>.Event

    /// Creates a new standard Dirac property algorithm.
    @inlinable
    public init() {}

    /// Checks if the graph satisfies Dirac's theorem for Hamiltonian cycles.
    ///
    /// Arcs keep their direction, so this is the directed form of the theorem (Ghouila-Houri): every
    /// vertex needs at least n/2 distinct successors and n/2 distinct predecessors. Loops and parallel
    /// arcs do not count. On a graph that stores each undirected edge in both directions, this is
    /// Dirac's condition that every vertex has at least n/2 neighbors.
    ///
    /// - Parameters:
    ///   - graph: The graph to check
    ///   - observation: An optional observation of algorithm progress.
    /// - Returns: `true` if the graph satisfies Dirac's theorem, `false` otherwise
    @inlinable
    public func satisfiesDirac(
        in graph: Graph,
        observation: AlgorithmObservation<Event>?
    ) -> Bool {
        let n = graph.vertexCount

        // Dirac's theorem requires at least 3 vertices
        guard n >= 3 else {
            observation?.receive(.insufficientVertexCount(n))
            return false
        }

        let minDegree = n / 2
        observation?.receive(.minimumDegreeComputed(minDegree))

        // Check if every vertex has at least n/2 distinct successors and n/2 distinct predecessors
        for vertex in graph.vertices() {
            let successors = Set(graph.successors(of: vertex)).subtracting([vertex]).count
            let predecessors = Set(graph.predecessors(of: vertex)).subtracting([vertex]).count
            let degree = min(successors, predecessors)
            observation?.receive(.vertexDegreeChecked(vertex: vertex, degree: degree, minimum: minDegree))

            // Compare without rounding: n/2 may be fractional, so check 2 × degree >= n
            if degree * 2 < n {
                observation?.receive(.vertexDegreeTooLow(vertex: vertex, degree: degree, minimum: minDegree))
                return false
            }
        }

        return true
    }
}
