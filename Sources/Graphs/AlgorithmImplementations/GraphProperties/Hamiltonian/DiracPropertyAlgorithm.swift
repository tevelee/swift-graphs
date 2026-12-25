#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Standard implementation of Dirac's theorem for Hamiltonian cycles.
    public struct DiracProperty<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph>: Sendable where Graph.VertexDescriptor: Hashable {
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
            check(HamiltonianInput(graph, retainingRows: false), closed: true, observation: observation)
        }

        @inlinable
        func check(_ input: HamiltonianInput<Graph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool {
            let cancellation = input.cancellation
            guard !cancellation.hasRunOut else { return false }
            let vertices = input.listing
            let n = vertices.count

            // Dirac's theorem requires at least 3 vertices
            guard n >= 3 else {
                observation?.receive(.insufficientVertexCount(n))
                return false
            }

            let minDegree = n / 2 + n % 2
            observation?.receive(.minimumDegreeComputed(minDegree))

            // Check if every vertex has at least n/2 distinct successors and n/2 distinct predecessors
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return false }
                let neighbors = input.neighborhood(of: vertex)
                guard !cancellation.hasRunOut else { return false }
                let degree = min(neighbors.successors.count, neighbors.predecessors)
                observation?.receive(.vertexDegreeChecked(vertex: vertex, degree: degree, minimum: minDegree))

                guard !cancellation.hasRunOut else { return false }
                if degree < minDegree {
                    observation?.receive(.vertexDegreeTooLow(vertex: vertex, degree: degree, minimum: minDegree))
                    return false
                }
            }

            return !cancellation.hasRunOut
        }
    }
#endif
