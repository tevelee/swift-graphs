#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    /// Standard implementation of Ore's theorem for Hamiltonian cycles.
    public struct OreProperty<Graph: IncidenceGraph & VertexListGraph & BidirectionalGraph>: Sendable where Graph.VertexDescriptor: Hashable {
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
            check(HamiltonianInput(graph, retainingRows: false), closed: true, observation: observation)
        }

        @inlinable
        func check(_ input: HamiltonianInput<Graph>, closed: Bool, observation: AlgorithmObservation<Event>?) -> Bool {
            let cancellation = input.cancellation
            guard !cancellation.hasRunOut else { return false }
            let vertices = input.listing
            let n = vertices.count

            // Ore's theorem requires at least 3 vertices
            guard n >= 3 else {
                observation?.receive(.insufficientVertexCount(n))
                return false
            }

            observation?.receive(.vertexCountChecked(n))

            var neighborhoods: [(successors: Set<Graph.VertexDescriptor>, predecessors: Int)] = []
            for vertex in vertices {
                guard !cancellation.hasRunOut else { return false }
                neighborhoods.append(input.neighborhood(of: vertex))
            }

            // Check both directions of every pair; each missing arc needs enough distinct neighbors
            for i in 0 ..< vertices.count {
                for j in (i + 1) ..< vertices.count {
                    guard !cancellation.hasRunOut else { return false }
                    let forward = neighborhoods[i].successors.contains(vertices[j])
                    let backward = neighborhoods[j].successors.contains(vertices[i])
                    observation?.receive(.vertexPairChecked(vertices[i], vertices[j], adjacent: forward && backward))

                    for (from, to, joined) in [(i, j, forward), (j, i, backward)] where !joined {
                        guard !cancellation.hasRunOut else { return false }
                        let u = vertices[from]
                        let v = vertices[to]
                        let degreeSum = neighborhoods[from].successors.count + neighborhoods[to].predecessors
                        observation?.receive(.degreeSumChecked(u, v, sum: degreeSum, required: n))

                        guard !cancellation.hasRunOut else { return false }
                        if degreeSum < n {
                            observation?.receive(.degreeSumTooLow(u, v, sum: degreeSum, required: n))
                            return false
                        }
                    }
                }
            }

            return !cancellation.hasRunOut
        }
    }
#endif
