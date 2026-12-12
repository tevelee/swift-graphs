#if !GRAPHS_USES_TRAITS || GRAPHS_ADVANCED
    import OrderedCollections

    /// Bron-Kerbosch algorithm for finding all maximal cliques.
    ///
    /// This algorithm finds all maximal cliques using the Bron-Kerbosch algorithm
    /// with pivoting for improved performance. An edge joins its two ends whichever way it points, so on a
    /// directed graph the cliques are those of its underlying undirected graph.
    /// Self-loops and parallel edges do not affect clique membership.
    ///
    /// - Complexity: O(3^(n/3)) in worst case, but typically much faster in practice
    public struct BronKerboschCliqueDetection<Graph: IncidenceGraph & VertexListGraph>
    where Graph.VertexDescriptor: Hashable {
        /// The vertex type of the graph.
        public typealias Vertex = Graph.VertexDescriptor
        /// The edge type of the graph.
        public typealias Edge = Graph.EdgeDescriptor

        /// An event emitted while Bron-Kerbosch clique detection advances.
        public enum Event {
            /// Exploration of a clique candidate started.
            case cliqueExplorationStarted([Vertex])
            /// A maximal clique was found.
            case cliqueFound([Vertex])
            /// A pivot vertex was chosen.
            case pivotChosen(Vertex)
            /// The search backtracked to a clique candidate.
            case cliqueBacktracked([Vertex])
        }

        /// Typed selectors for Bron-Kerbosch events.
        public enum EventCases {
            /// Selects clique-exploration starts.
            public static var cliqueExplorationStarted: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueExplorationStarted(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects discovered maximal cliques.
            public static var cliqueFound: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueFound(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects chosen pivots.
            public static var pivotChosen: AlgorithmEventCase<Event, Vertex> {
                .init {
                    guard case .pivotChosen(let value) = $0 else { return nil }
                    return value
                }
            }

            /// Selects backtracked clique candidates.
            public static var cliqueBacktracked: AlgorithmEventCase<Event, [Vertex]> {
                .init {
                    guard case .cliqueBacktracked(let value) = $0 else { return nil }
                    return value
                }
            }
        }

        /// The graph to find cliques in.
        @usableFromInline
        let graph: Graph

        /// Creates a new Bron-Kerbosch clique detection algorithm.
        ///
        /// - Parameter graph: The graph to find cliques in
        @inlinable
        public init(on graph: Graph) {
            self.graph = graph
        }

        /// Finds all maximal cliques using Bron-Kerbosch with pivoting.
        ///
        /// - Parameter observation: An optional algorithm observation.
        /// - Returns: The clique detection result
        @inlinable
        public func findCliques(
            observation: AlgorithmObservation<Event>? = nil
        ) -> CliqueDetectionResult<Vertex> {
            let vertices = OrderedSet(graph.vertices())
            // An edge joins its ends in either direction, as in the colorings, so the relation is symmetric.
            let adjacency = graph.incidentNeighbors()
            let neighbors = vertices.map { vertex in
                Set(
                    (adjacency[vertex] ?? []).compactMap { next in
                        next == vertex ? nil : vertices.firstIndex(of: next)
                    }
                )
            }
            var cliques: [[Vertex]] = []
            var clique: [Vertex] = []

            func explore(candidates: Set<Int>, excluded: Set<Int>) {
                if candidates.isEmpty && excluded.isEmpty {
                    if !clique.isEmpty {
                        observation?.receive(.cliqueFound(clique))
                        cliques.append(clique)
                    }
                    return
                }

                observation?.receive(.cliqueExplorationStarted(clique))
                let pivot = Self.choosePivot(from: candidates.union(excluded), in: candidates, neighbors: neighbors)
                observation?.receive(.pivotChosen(vertices[pivot]))

                var remaining = candidates
                var explored = excluded
                // Set order follows storage addresses; vertex-list order keeps the result the same on every call.
                for index in candidates.subtracting(neighbors[pivot]).sorted() {
                    if graph.hasRunOut { return }
                    clique.append(vertices[index])
                    explore(candidates: remaining.intersection(neighbors[index]), excluded: explored.intersection(neighbors[index]))
                    clique.removeLast()
                    remaining.remove(index)
                    explored.insert(index)
                    observation?.receive(.cliqueBacktracked(clique))
                }
            }

            explore(candidates: Set(vertices.indices), excluded: [])
            return CliqueDetectionResult(cliques: cliques)
        }

        @usableFromInline
        static func choosePivot(from choices: Set<Int>, in candidates: Set<Int>, neighbors: [Set<Int>]) -> Int {
            // Ties go to the earliest vertex in list order, so the search does not depend on set order.
            let scored = choices.sorted().lazy.map { vertex in
                let adjacent = neighbors[vertex]
                let (smaller, larger) = adjacent.count < candidates.count ? (adjacent, candidates) : (candidates, adjacent)
                let degree = smaller.reduce(0) { count, neighbor in count + (larger.contains(neighbor) ? 1 : 0) }
                return (vertex: vertex, degree: degree)
            }
            // The caller handles the empty union before choosing a pivot.
            return scored.max { $0.degree < $1.degree }!.vertex
        }
    }

    extension BronKerboschCliqueDetection: CliqueDetectionAlgorithm {
        @inlinable
        public func findCliques(
            in graph: Graph,
            observation: AlgorithmObservation<Event>?
        ) -> CliqueDetectionResult<Graph.VertexDescriptor> {
            BronKerboschCliqueDetectionAlgorithm<Graph>()
                .findCliques(in: graph, observation: observation)
        }
    }
#endif
